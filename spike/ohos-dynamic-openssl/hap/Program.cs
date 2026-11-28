// Licensed to the .NET Foundation under one or more agreements.
// The .NET Foundation licenses this file to you under the MIT license.

using System.Net.Http;
using System.Security.Cryptography;
using Microsoft.OpenHarmony.Hosting;

static void Log(string message)
{
    Console.WriteLine(message);
    OpenHarmonyBridge.WriteStatus(message);
}

// The host runs Main on the application's main thread, so keep it quick and do
// the crypto/TLS probe from a worker after the bridge has a context.
var worker = new Thread(() =>
{
    for (int i = 0; i < 300 && OpenHarmonyBridge.Context is null; i++)
    {
        Thread.Sleep(100);
    }

    try
    {
        Log($"dynamic-hap-probe context={OpenHarmonyBridge.Context is not null}");
    }
    catch (Exception ex)
    {
        Console.WriteLine($"dynamic-hap-probe status failed: {ex.GetType().Name}: {ex.Message}");
    }

    try
    {
        using var rsa = RSA.Create(2048);
        Log($"dynamic-hap-probe rsa=PASS keysize={rsa.KeySize}");
    }
    catch (Exception ex)
    {
        Log($"dynamic-hap-probe rsa=FAIL {ex.GetType().Name}: {ex.Message}");
    }

    try
    {
        using var http = new HttpClient { Timeout = TimeSpan.FromSeconds(20) };
        var body = http.GetStringAsync("https://example.com").GetAwaiter().GetResult();
        Log($"dynamic-hap-probe tls=PASS bytes={body.Length}");
    }
    catch (Exception ex)
    {
        Log($"dynamic-hap-probe tls=FAIL {ex.GetType().Name}: {ex.Message}");
    }

    Thread.Sleep(TimeSpan.FromSeconds(30));
});
worker.IsBackground = false;
worker.Start();
return 0;
