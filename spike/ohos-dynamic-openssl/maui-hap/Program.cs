// Licensed to the .NET Foundation under one or more agreements.
// The .NET Foundation licenses this file to you under the MIT license.

using Microsoft.Extensions.DependencyInjection;
using Microsoft.Maui;
using Microsoft.Maui.Hosting;
using Microsoft.Maui.Platform;
using Microsoft.OpenHarmony.Hosting;

namespace MauiHapProbe;

public static class Program
{
    public static int Main(string[] args)
    {
        CryptoProbe.Run();

        var builder = MauiApp.CreateBuilder();
        builder.UseOpenHarmony();
        builder.UseMauiApp<App>();
        var app = builder.Build();
        var host = app.Services.GetRequiredService<OpenHarmonyMauiAppHost>();
        host.Run(app.Services.GetRequiredService<IApplication>());
        return 0;
    }
}
