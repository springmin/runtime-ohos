using System.Runtime.InteropServices;

// Probe the OpenHarmony/HarmonyOS NetworkKit NDK certificate APIs from .NET.
//
//   dotnet run -c Release -- single <cert.pem> [ca.pem]
//   dotnet run -c Release -- chain <host> <leaf.pem> <intermediate.pem> [root.pem ...]
//
// "single" calls OH_NetStack_CertVerification (since API 11).
// "chain" calls OH_NetStack_CreateAndVerifySortedCertChain (since API 26):
// it sorts the supplied chain, validates it against the system preset CA and
// checks the hostname.
//
// This is a feasibility probe, not a product backend. The NDK library is
// loaded by absolute path so it also works from a shell-launched dotnet; a HAP
// can use DllImport("libnet_ssl.so").

[StructLayout(LayoutKind.Sequential)]
struct CertBlob
{
    public int type;   // 0 = PEM, 1 = DER
    public uint size;
    public IntPtr data;
}

[UnmanagedFunctionPointer(CallingConvention.Cdecl)]
delegate uint CertVerification(ref CertBlob cert, IntPtr caCert);

[UnmanagedFunctionPointer(CallingConvention.Cdecl)]
delegate uint CreateAndVerify(IntPtr certs, UIntPtr certCount, IntPtr caCert,
    [MarshalAs(UnmanagedType.LPUTF8Str)] string hostname, out IntPtr outChain, out UIntPtr outCount);

[UnmanagedFunctionPointer(CallingConvention.Cdecl)]
delegate void FreeChain(IntPtr chain, UIntPtr count);

static class Program
{
    const string LibPath = "/system/lib64/ndk/libnet_ssl.so";

    static int Main(string[] args)
    {
        string mode = args.Length > 0 ? args[0] : "chain";
        return mode switch
        {
            "single" => Single(args),
            "chain" => Chain(args),
            _ => Usage(),
        };
    }

    static int Usage()
    {
        Console.Error.WriteLine("usage: single <cert.pem> [ca.pem] | chain <host> <leaf.pem> <intermediate.pem> [root.pem ...]");
        return 2;
    }

    static IntPtr Alloc(byte[] bytes)
    {
        IntPtr p = Marshal.AllocHGlobal(bytes.Length);
        Marshal.Copy(bytes, 0, p, bytes.Length);
        return p;
    }

    static CertBlob Blob(string path)
    {
        byte[] bytes = File.ReadAllBytes(path);
        return new CertBlob { type = 0, size = (uint)bytes.Length, data = Alloc(bytes) };
    }

    static void Free(CertBlob blob) => Marshal.FreeHGlobal(blob.data);

    static int Single(string[] args)
    {
        if (args.Length < 2) return Usage();
        CertBlob cert = Blob(args[1]);
        IntPtr ca = IntPtr.Zero;
        try
        {
            if (args.Length > 2)
            {
                CertBlob caBlob = Blob(args[2]);
                ca = caBlob.data;
            }
            IntPtr lib = NativeLibrary.Load(LibPath);
            var verify = Marshal.GetDelegateForFunctionPointer<CertVerification>(
                NativeLibrary.GetExport(lib, "OH_NetStack_CertVerification"));
            uint rc = verify(ref cert, ca);
            Console.WriteLine($"single cert={args[1]} ca={(args.Length > 2 ? args[2] : "<system>")} rc={rc} {Describe(rc)}");
        }
        finally
        {
            Free(cert);
            if (ca != IntPtr.Zero) Marshal.FreeHGlobal(ca);
        }
        return 0;
    }

    static int Chain(string[] args)
    {
        if (args.Length < 4) return Usage();
        string host = args[1];
        string[] files = args[2..];
        int n = files.Length;
        int size = Marshal.SizeOf<CertBlob>();
        IntPtr arr = Marshal.AllocHGlobal(size * n);
        var blobs = new CertBlob[n];
        try
        {
            for (int i = 0; i < n; i++)
            {
                blobs[i] = Blob(files[i]);
                Marshal.StructureToPtr(blobs[i], arr + i * size, false);
            }
            IntPtr lib = NativeLibrary.Load(LibPath);
            var create = Marshal.GetDelegateForFunctionPointer<CreateAndVerify>(
                NativeLibrary.GetExport(lib, "OH_NetStack_CreateAndVerifySortedCertChain"));
            var free = Marshal.GetDelegateForFunctionPointer<FreeChain>(
                NativeLibrary.GetExport(lib, "OH_NetStack_FreeCertChain"));
            uint rc = create(arr, (UIntPtr)n, IntPtr.Zero, host, out IntPtr chain, out UIntPtr count);
            Console.WriteLine($"chain host={host} certs={n} rc={rc} sorted={count}");
            if (rc == 0 && chain != IntPtr.Zero) free(chain, count);
        }
        finally
        {
            foreach (CertBlob blob in blobs) Free(blob);
            Marshal.FreeHGlobal(arr);
        }
        return 0;
    }

    static string Describe(uint rc) => rc switch
    {
        0 => "OK",
        2305001 => "unknown",
        2305002 => "issuer missing",
        2305003 => "CRL missing",
        2305009 => "not yet valid",
        2305010 => "expired",
        2305011 => "CRL not yet valid",
        2305012 => "CRL expired",
        2305023 => "revoked",
        2305024 => "invalid CA",
        2305027 => "untrusted",
        _ => "other",
    };
}
