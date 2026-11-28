// Licensed to the .NET Foundation under one or more agreements.
// The .NET Foundation licenses this file to you under the MIT license.

using System.Net.Http;
using System.Security.Cryptography;
using System.Security.Cryptography.X509Certificates;

string mode = args.Length > 0 ? args[0] : "all";
Console.WriteLine($"dynamic-openssl start mode={mode}");

if (mode is "hash" or "hashpar" or "all")
{
    if (mode == "hashpar")
    {
        Parallel.For(0, 20000, i =>
        {
            Span<byte> buf = stackalloc byte[64];
            BitConverter.TryWriteBytes(buf, i);
            SHA256.HashData(buf);
            SHA512.HashData(buf);
        });
    }
    else
    {
        for (int i = 0; i < 1000; i++) SHA256.HashData("hello"u8);
    }
    Console.WriteLine("hashpar ok");
}

if (mode is "x509" or "x509par" or "all")
{
    if (mode == "x509par")
    {
        Parallel.For(0, 200, _ =>
        {
            using var rsa = RSA.Create(2048);
            var req = new CertificateRequest("CN=dynamic-probe", rsa, HashAlgorithmName.SHA256, RSASignaturePadding.Pkcs1);
            using var cert = req.CreateSelfSigned(DateTimeOffset.UtcNow.AddDays(-1), DateTimeOffset.UtcNow.AddDays(1));
            using var chain = new X509Chain();
            chain.Build(cert);
        });
    }
    else
    {
        using var rsa = RSA.Create(2048);
        var req = new CertificateRequest("CN=dynamic-probe", rsa, HashAlgorithmName.SHA256, RSASignaturePadding.Pkcs1);
        using var cert = req.CreateSelfSigned(DateTimeOffset.UtcNow.AddDays(-1), DateTimeOffset.UtcNow.AddDays(1));
        using var chain = new X509Chain();
        if (!chain.Build(cert)) throw new Exception("chain build failed");
    }
    Console.WriteLine("x509par ok");
}

if (mode is "rsa" or "all")
{
    using var rsa = RSA.Create(2048);
    var sig = rsa.SignData("hello"u8, HashAlgorithmName.SHA256, RSASignaturePadding.Pkcs1);
    if (!rsa.VerifyData("hello"u8, sig, HashAlgorithmName.SHA256, RSASignaturePadding.Pkcs1))
        throw new Exception("RSA verify failed");
    Console.WriteLine("rsa ok");
}

if (mode is "https" or "all")
{
    using var http = new HttpClient { Timeout = TimeSpan.FromSeconds(20) };
    var body = http.GetStringAsync("https://example.com").GetAwaiter().GetResult();
    Console.WriteLine($"https ok bytes={body.Length}");
}

Console.WriteLine("dynamic-openssl done");
