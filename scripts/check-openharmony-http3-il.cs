// Verifies that an OpenHarmony runtime-pack System.Net.Http.dll still contains
// the HTTP/3 client path (ILLink must not trim/fold it away because an implementation
// reference resolved to the platform-not-supported System.Net.Quic flavor).
//
// Usage: dotnet run scripts/check-openharmony-http3-il.cs -- <path/System.Net.Http.dll>
using System.Reflection.Emit;
using System.Reflection.Metadata;
using System.Reflection.Metadata.Ecma335;
using System.Reflection.PortableExecutable;
using System.Security.Cryptography;

if (args.Length != 1)
{
    Console.Error.WriteLine("usage: check-openharmony-http3-il.cs <System.Net.Http.dll>");
    return 2;
}

string path = args[0];
using var fs = File.OpenRead(path);
using var pe = new PEReader(fs);
var md = pe.GetMetadataReader();

TypeDefinitionHandle FindType(string ns, string name)
{
    foreach (var th in md.TypeDefinitions)
    {
        var t = md.GetTypeDefinition(th);
        if (md.GetString(t.Namespace) == ns && md.GetString(t.Name) == name)
            return th;
    }
    return default;
}

MethodDefinitionHandle FindMethod(TypeDefinitionHandle type, string name)
{
    var t = md.GetTypeDefinition(type);
    foreach (var mh in t.GetMethods())
    {
        var m = md.GetMethodDefinition(mh);
        if (md.GetString(m.Name) == name)
            return mh;
    }
    return default;
}

string ResolveMethod(EntityHandle h, out string kind)
{
    kind = h.Kind.ToString();
    try
    {
        if (h.Kind == HandleKind.MethodDefinition)
        {
            var m = md.GetMethodDefinition((MethodDefinitionHandle)h);
            var t = md.GetTypeDefinition(m.GetDeclaringType());
            return md.GetString(t.Namespace) + "." + md.GetString(t.Name) + "::" + md.GetString(m.Name);
        }
        if (h.Kind == HandleKind.MemberReference)
        {
            var m = md.GetMemberReference((MemberReferenceHandle)h);
            string parent = "?";
            if (m.Parent.Kind == HandleKind.TypeDefinition)
            {
                var t = md.GetTypeDefinition((TypeDefinitionHandle)m.Parent);
                parent = md.GetString(t.Namespace) + "." + md.GetString(t.Name);
            }
            else if (m.Parent.Kind == HandleKind.TypeReference)
            {
                var t = md.GetTypeReference((TypeReferenceHandle)m.Parent);
                parent = md.GetString(t.Namespace) + "." + md.GetString(t.Name);
            }
            else if (m.Parent.Kind == HandleKind.TypeSpecification)
            {
                parent = "<typespec>";
            }
            return parent + "::" + md.GetString(m.Name);
        }
        if (h.Kind == HandleKind.MethodSpecification)
        {
            var s = md.GetMethodSpecification((MethodSpecificationHandle)h);
            return ResolveMethod(s.Method, out kind);
        }
    }
    catch
    {
    }
    return "<unknown>";
}

var one = new Dictionary<short, OpCode>();
foreach (var f in typeof(OpCodes).GetFields(System.Reflection.BindingFlags.Public | System.Reflection.BindingFlags.Static))
{
    if (f.GetValue(null) is OpCode op) one[op.Value] = op;
}

void ScanCalls(MethodDefinitionHandle mh, List<string> calls)
{
    var m = md.GetMethodDefinition(mh);
    if (m.RelativeVirtualAddress == 0) return;
    byte[] il;
    try { il = pe.GetMethodBody(m.RelativeVirtualAddress).GetILBytes()!; }
    catch { return; }
    int i = 0;
    while (i < il.Length)
    {
        short val = il[i++];
        if (val == 0xfe) val = (short)(0xfe00 | il[i++]);
        if (!one.TryGetValue(val, out var op)) break;
        switch (op.OperandType)
        {
            case OperandType.InlineNone: break;
            case OperandType.ShortInlineI:
            case OperandType.ShortInlineVar:
            case OperandType.ShortInlineBrTarget:
                i += 1; break;
            case OperandType.InlineVar:
                i += 2; break;
            case OperandType.InlineI:
            case OperandType.ShortInlineR:
            case OperandType.InlineBrTarget:
                i += 4; break;
            case OperandType.InlineI8:
            case OperandType.InlineR:
                i += 8; break;
            case OperandType.InlineString:
                i += 4; break;
            case OperandType.InlineSig:
                i += 4; break;
            case OperandType.InlineSwitch:
            {
                if (i + 4 > il.Length) return;
                int n = BitConverter.ToInt32(il, i);
                i += 4 + 4 * n;
                break;
            }
            case OperandType.InlineMethod:
            case OperandType.InlineField:
            case OperandType.InlineType:
            case OperandType.InlineTok:
            {
                if (i + 4 > il.Length) return;
                int tok = BitConverter.ToInt32(il, i);
                i += 4;
                if (op.OperandType == OperandType.InlineMethod && (op.Name == "call" || op.Name == "callvirt"))
                {
                    try
                    {
                        var h = MetadataTokens.EntityHandle(tok);
                        calls.Add(ResolveMethod(h, out _));
                    }
                    catch { }
                }
                break;
            }
            default:
                return;
        }
    }
}

var pool = FindType("System.Net.Http", "HttpConnectionPool");
if (pool.IsNil)
{
    Console.Error.WriteLine($"HTTP3_ILLINK_CHECK_FAIL {path}: System.Net.Http.HttpConnectionPool type not found");
    return 1;
}

var send = FindMethod(pool, "SendWithVersionDetectionAndRetryAsync");
if (send.IsNil)
{
    Console.Error.WriteLine($"HTTP3_ILLINK_CHECK_FAIL {path}: SendWithVersionDetectionAndRetryAsync not found");
    return 1;
}

var http3 = FindMethod(pool, "TrySendUsingHttp3Async");
if (http3.IsNil)
{
    Console.Error.WriteLine($"HTTP3_ILLINK_CHECK_FAIL {path}: TrySendUsingHttp3Async trimmed from HttpConnectionPool");
    return 1;
}
if (md.GetMethodDefinition(http3).RelativeVirtualAddress == 0)
{
    Console.Error.WriteLine($"HTTP3_ILLINK_CHECK_FAIL {path}: TrySendUsingHttp3Async has no IL body");
    return 1;
}

var calls = new List<string>();
ScanCalls(send, calls);
// Also scan other pool methods in case the call moved to a helper in a future runtime.
foreach (var mh in md.GetTypeDefinition(pool).GetMethods())
{
    if (!mh.Equals(send)) ScanCalls(mh, calls);
}
bool callsHttp3 = calls.Any(c => c.Contains("System.Net.Http.HttpConnectionPool::TrySendUsingHttp3Async", StringComparison.Ordinal));
bool checksQuicSupported = calls.Any(c => c.Contains("System.Net.Quic.QuicConnection::get_IsSupported", StringComparison.Ordinal));
if (!callsHttp3)
{
    Console.Error.WriteLine($"HTTP3_ILLINK_CHECK_FAIL {path}: no call to TrySendUsingHttp3Async from HttpConnectionPool methods");
    return 1;
}
if (!checksQuicSupported)
{
    Console.Error.WriteLine($"HTTP3_ILLINK_CHECK_FAIL {path}: QuicConnection.get_IsSupported call not found (ILLink folded IsSupported?)");
    return 1;
}

string sha = Convert.ToHexString(SHA256.HashData(File.ReadAllBytes(path))).ToLowerInvariant();
Console.WriteLine($"HTTP3_ILLINK_CHECK_OK {path} sha256={sha} method=TrySendUsingHttp3Async calls={callsHttp3} quicSupportedCall={checksQuicSupported}");
return 0;
