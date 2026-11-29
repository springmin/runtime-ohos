// Licensed to the .NET Foundation under one or more agreements.
// The .NET Foundation licenses this file to you under the MIT license.

using System.Net.Http;
using System.Runtime.InteropServices;
using System.Security.Cryptography;

namespace MauiHapProbe;

public static class CryptoProbe
{
    public static string RsaStatus { get; private set; } = "RSA: pending";
    public static string TlsStatus { get; private set; } = "TLS: pending";

    public static void Run()
    {
        Hilog.Info("dynamic-hap-probe managed start");

        try
        {
            using var rsa = RSA.Create(2048);
            RsaStatus = $"RSA: PASS ({rsa.KeySize} bits)";
            Hilog.Info($"dynamic-hap-probe rsa=PASS keysize={rsa.KeySize}");
        }
        catch (Exception ex)
        {
            RsaStatus = $"RSA: FAIL {ex.GetType().Name}";
            Hilog.Info($"dynamic-hap-probe rsa=FAIL {ex.GetType().Name}: {ex.Message}");
        }

        try
        {
            using var http = new HttpClient { Timeout = TimeSpan.FromSeconds(20) };
            var body = http.GetStringAsync("https://example.com").GetAwaiter().GetResult();
            TlsStatus = $"TLS: PASS ({body.Length} bytes)";
            Hilog.Info($"dynamic-hap-probe tls=PASS bytes={body.Length}");
        }
        catch (Exception ex)
        {
            TlsStatus = $"TLS: FAIL {ex.GetType().Name}";
            Hilog.Info($"dynamic-hap-probe tls=FAIL {ex.GetType().Name}: {ex.Message}");
        }
    }
}

public static class Hilog
{
    [DllImport("libhilog_ndk.z.so", EntryPoint = "OH_LOG_PrintMsg")]
    private static extern int OH_LOG_PrintMsg(int type, int level, uint domain, string tag, string message);

    public static void Info(string message)
    {
        try
        {
            _ = OH_LOG_PrintMsg(0, 4, 0x0000, "dynamic-hap-probe", message);
        }
        catch
        {
            // Hilog is best-effort; the UI still shows the status.
        }
    }
}
