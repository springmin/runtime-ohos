// Licensed to the .NET Foundation under one or more agreements.
// The .NET Foundation licenses this file to you under the MIT license.

using System.Net;
using System.Net.Http;
using System.Net.Security;
using System.Runtime.InteropServices;
using System.Security.Cryptography;
using Microsoft.OpenHarmony.Hosting;
using HostCanvas = Microsoft.OpenHarmony.Hosting.OpenHarmonyCanvas;
using MauiCanvas = Microsoft.OpenHarmony.Maui.Graphics.OpenHarmonyCanvas;
using MauiColors = Microsoft.Maui.Graphics.Colors;
using MauiHorizontal = Microsoft.Maui.Graphics.HorizontalAlignment;
using MauiVertical = Microsoft.Maui.Graphics.VerticalAlignment;

namespace DynamicHapProbe;

public static class Program
{
    public static int Main(string[] args) => Run();

    public static int Run()
    {
static void Log(string message)
{
    Console.WriteLine(message);
    Hilog.Info(message);
    OpenHarmonyBridge.WriteStatus(message);
}

Hilog.Info("dynamic-hap-probe managed start");

int surfaceWidth = 0;
int surfaceHeight = 0;
bool needsFrame = false;
string rsaStatus = "RSA: pending";
string tlsStatus = "TLS: pending";
var maui = new MauiCanvas();

void DrawUi()
{
    if (surfaceWidth <= 0 || surfaceHeight <= 0 || !HostCanvas.Begin(surfaceWidth, surfaceHeight))
    {
        return;
    }

    maui.FillColor = MauiColors.DarkSlateBlue;
    maui.FillRectangle(0, 0, surfaceWidth, surfaceHeight);
    maui.FontColor = MauiColors.White;
    maui.FontSize = 44;
    maui.DrawString("Dynamic OpenSSL HAP", 32, 32, surfaceWidth - 64, 56,
        MauiHorizontal.Left, MauiVertical.Center);
    maui.FontSize = 30;
    maui.DrawString("app-local libssl/libcrypto + dynamic shim", 32, 96, surfaceWidth - 64, 48,
        MauiHorizontal.Left, MauiVertical.Center);
    maui.FontSize = 40;
    maui.DrawString(rsaStatus, 32, surfaceHeight / 2 - 60, surfaceWidth - 64, 60,
        MauiHorizontal.Left, MauiVertical.Center);
    maui.DrawString(tlsStatus, 32, surfaceHeight / 2 + 10, surfaceWidth - 64, 60,
        MauiHorizontal.Left, MauiVertical.Center);
    HostCanvas.Present();
    Log($"dynamic-hap-probe frame drawn {surfaceWidth}x{surfaceHeight}");
}

OpenHarmonyBridge.SurfaceChanged += surface =>
{
    if (surface.State != OpenHarmonySurfaceState.Destroyed)
    {
        surfaceWidth = surface.Width;
        surfaceHeight = surface.Height;
        needsFrame = true;
    }
};

OpenHarmonyBridge.Frame += _ =>
{
    if (needsFrame)
    {
        needsFrame = false;
        DrawUi();
    }
};

// The host runs Main on the application's main thread, so keep it quick and do
// the crypto/TLS probe from a worker after the bridge has a context.
var worker = new Thread(() =>
{
    for (int i = 0; i < 300 && OpenHarmonyBridge.Context is null; i++)
    {
        Thread.Sleep(100);
    }

    Log($"dynamic-hap-probe context={OpenHarmonyBridge.Context is not null}");

    try
    {
        using var rsa = RSA.Create(2048);
        rsaStatus = $"RSA: PASS ({rsa.KeySize} bits)";
        Log($"dynamic-hap-probe rsa=PASS keysize={rsa.KeySize}");
    }
    catch (Exception ex)
    {
        rsaStatus = $"RSA: FAIL {ex.GetType().Name}";
        Log($"dynamic-hap-probe rsa=FAIL {ex.GetType().Name}: {ex.Message}");
    }

    needsFrame = true;

    try
    {
        string subject = "unknown";
        string issuer = "unknown";
        SslPolicyErrors certErrors = SslPolicyErrors.RemoteCertificateNotAvailable;
        using var handler = new HttpClientHandler
        {
            // Keep default chain validation semantics (return true only when
            // the platform reports no errors) while capturing the certificate
            // identity for the evidence log.
            ServerCertificateCustomValidationCallback = (_, certificate, _, errors) =>
            {
                subject = certificate?.Subject ?? "none";
                issuer = certificate?.Issuer ?? "none";
                certErrors = errors;
                return errors == SslPolicyErrors.None;
            }
        };
        using var http = new HttpClient(handler) { Timeout = TimeSpan.FromSeconds(20) };
        using var response = http.GetAsync("https://example.com").GetAwaiter().GetResult();
        var body = response.Content.ReadAsStringAsync().GetAwaiter().GetResult();
        tlsStatus = $"TLS: PASS ({body.Length} B, HTTP/{response.Version}, cert OK)";
        Log($"dynamic-hap-probe tls=PASS bytes={body.Length} http_version={response.Version} cert_errors={certErrors} subject=\"{subject}\" issuer=\"{issuer}\"");
    }
    catch (Exception ex)
    {
        tlsStatus = $"TLS: FAIL {ex.GetType().Name}";
        Log($"dynamic-hap-probe tls=FAIL {ex.GetType().Name}: {ex.Message}");
    }

    needsFrame = true;
    Thread.Sleep(TimeSpan.FromSeconds(60));
});
worker.IsBackground = false;
worker.Start();
return 0;
}

static class Hilog
{
    // OH_LOG_PrintMsg is the non-variadic hilog entry point; the varargs
    // OH_LOG_Print P/Invoke did not produce lines in the HAP probe.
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
            // Hilog is best-effort; the canvas and status file remain available.
        }
    }
}
}
