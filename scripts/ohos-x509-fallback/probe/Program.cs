using System.Security.Cryptography.X509Certificates;

if (args.Length < 3 || args[0] != "managed")
{
    Console.Error.WriteLine("usage: globprobe managed <leaf.pem> <ca.pem> [intermediate.pem]");
    return 2;
}
string backend = Environment.GetEnvironmentVariable("DOTNET_OPENHARMONY_X509_BACKEND") ?? "(unset)";
var leaf = X509CertificateLoader.LoadCertificateFromFile(args[1]);
var ca = X509CertificateLoader.LoadCertificateFromFile(args[2]);
using var chain = new X509Chain();
chain.ChainPolicy.TrustMode = X509ChainTrustMode.CustomRootTrust;
chain.ChainPolicy.CustomTrustStore.Add(ca);
chain.ChainPolicy.RevocationMode = X509RevocationMode.NoCheck;
chain.ChainPolicy.VerificationFlags = X509VerificationFlags.NoFlag;
if (args.Length > 3)
    chain.ChainPolicy.ExtraStore.Add(X509CertificateLoader.LoadCertificateFromFile(args[3]));
bool ok = chain.Build(leaf);
string status = string.Join(",", chain.ChainStatus.Select(s => s.Status));
Console.WriteLine($"managed backend={backend} leaf={Path.GetFileName(args[1])} ca={Path.GetFileName(args[2])} extra={(args.Length > 3 ? Path.GetFileName(args[3]) : "-")} ok={ok} status=[{status}]");
return ok ? 0 : 1;
