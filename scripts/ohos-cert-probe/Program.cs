using System.Net.Security;
using System.Net.Sockets;
using System.Runtime.InteropServices;
using System.Security.Cryptography.X509Certificates;

// Probe the OpenHarmony/HarmonyOS NetworkKit NDK certificate APIs from .NET.
//
//   dotnet run -c Release -- single <cert.pem> [ca.pem]
//   dotnet run -c Release -- chain <host> <leaf.pem> <intermediate.pem> [root.pem ...]
//   dotnet run -c Release -- managed <leaf.pem> <ca.pem> [intermediate.pem]
//   dotnet run -c Release -- tls <host>
//
// "single" calls OH_NetStack_CertVerification (since API 11).
// "chain" calls OH_NetStack_CreateAndVerifySortedCertChain (since API 26).
// "managed" builds an X509Chain with CustomRootTrust and exercises the shim's
// DOTNET_OPENHARMONY_X509_BACKEND=openharmony path (or OpenSSL with any other value).
// "tls" makes an SslStream connection and prints the negotiated protocol.
//
// This is a feasibility/gate probe, not a product backend. The NDK library is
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
delegate uint CertVerification(IntPtr cert, IntPtr caCert);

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
            "managed" => Managed(args),
            "tls" => Tls(args),
            _ => Usage(),
        };
    }

    static int Usage()
    {
        Console.Error.WriteLine(
            "usage: single <cert.pem> [ca.pem] | chain <host> <leaf.pem> <intermediate.pem> [root.pem ...] | " +
            "managed <leaf.pem> <ca.pem> [intermediate.pem] | tls <host>");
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

    static IntPtr BlobPtr(CertBlob blob)
    {
        IntPtr p = Marshal.AllocHGlobal(Marshal.SizeOf<CertBlob>());
        Marshal.StructureToPtr(blob, p, false);
        return p;
    }

    static void Free(CertBlob blob) => Marshal.FreeHGlobal(blob.data);

    static int Single(string[] args)
    {
        if (args.Length < 2) return Usage();
        CertBlob cert = Blob(args[1]);
        CertBlob ca = default;
        IntPtr certPtr = IntPtr.Zero;
        IntPtr caPtr = IntPtr.Zero;
        try
        {
            certPtr = BlobPtr(cert);
            if (args.Length > 2)
            {
                ca = Blob(args[2]);
                caPtr = BlobPtr(ca);
            }
            IntPtr lib = NativeLibrary.Load(LibPath);
            var verify = Marshal.GetDelegateForFunctionPointer<CertVerification>(
                NativeLibrary.GetExport(lib, "OH_NetStack_CertVerification"));
            uint rc = verify(certPtr, caPtr);
            Console.WriteLine($"single cert={args[1]} ca={(args.Length > 2 ? args[2] : "<system>")} rc={rc} {Describe(rc)}");
        }
        finally
        {
            Free(cert);
            if (caPtr != IntPtr.Zero)
            {
                Free(ca);
                Marshal.FreeHGlobal(caPtr);
            }
            if (certPtr != IntPtr.Zero) Marshal.FreeHGlobal(certPtr);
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

    static int Managed(string[] args)
    {
        if (args.Length < 3) return Usage();
        string backend = Environment.GetEnvironmentVariable("DOTNET_OPENHARMONY_X509_BACKEND") ?? "(unset)";

        var leaf = X509CertificateLoader.LoadCertificateFromFile(args[1]);
        var ca = X509CertificateLoader.LoadCertificateFromFile(args[2]);

        using var chain = new X509Chain();
        chain.ChainPolicy.TrustMode = X509ChainTrustMode.CustomRootTrust;
        chain.ChainPolicy.CustomTrustStore.Add(ca);
        chain.ChainPolicy.RevocationMode = X509RevocationMode.NoCheck;
        chain.ChainPolicy.VerificationFlags = X509VerificationFlags.NoFlag;
        if (args.Length > 3)
        {
            chain.ChainPolicy.ExtraStore.Add(X509CertificateLoader.LoadCertificateFromFile(args[3]));
        }

        bool ok = chain.Build(leaf);
        string status = string.Join(",", chain.ChainStatus.Select(s => s.Status));
        Console.WriteLine($"managed backend={backend} leaf={Path.GetFileName(args[1])} ca={Path.GetFileName(args[2])} " +
            $"extra={(args.Length > 3 ? Path.GetFileName(args[3]) : "-")} ok={ok} status=[{status}]");
        return ok ? 0 : 1;
    }

    static int Tls(string[] args)
    {
        if (args.Length < 2) return Usage();
        string host = args[1];
        string backend = Environment.GetEnvironmentVariable("DOTNET_OPENHARMONY_X509_BACKEND") ?? "(unset)";
        using var tcp = new TcpClient(host, 443);
        using var ssl = new SslStream(tcp.GetStream(), false);
        ssl.AuthenticateAsClient(host);
        var remote = new X509Certificate2(ssl.RemoteCertificate!);
        Console.WriteLine($"tls backend={backend} host={host} auth={ssl.IsAuthenticated} " +
            $"proto={ssl.SslProtocol} subject={remote.GetNameInfo(X509NameType.SimpleName, false)}");
        return ssl.IsAuthenticated ? 0 : 1;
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
