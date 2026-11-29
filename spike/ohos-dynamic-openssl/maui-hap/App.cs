// Licensed to the .NET Foundation under one or more agreements.
// The .NET Foundation licenses this file to you under the MIT license.

using Microsoft.Maui.Controls;
using Microsoft.Maui.Graphics;

namespace MauiHapProbe;

public sealed class App : Application
{
    public App()
    {
        MainPage = new ContentPage
        {
            BackgroundColor = Colors.DarkSlateBlue,
            Content = new VerticalStackLayout
            {
                Padding = new Thickness(32),
                Spacing = 20,
                Children =
                {
                    new Label
                    {
                        Text = "Dynamic OpenSSL HAP",
                        FontSize = 36,
                        TextColor = Colors.White,
                    },
                    new Label
                    {
                        Text = "MAUI host + app-local libssl/libcrypto",
                        FontSize = 22,
                        TextColor = Colors.LightBlue,
                    },
                    new Label
                    {
                        Text = CryptoProbe.RsaStatus,
                        FontSize = 30,
                        TextColor = Colors.White,
                    },
                    new Label
                    {
                        Text = CryptoProbe.TlsStatus,
                        FontSize = 30,
                        TextColor = Colors.White,
                    },
                },
            },
        };
    }
}
