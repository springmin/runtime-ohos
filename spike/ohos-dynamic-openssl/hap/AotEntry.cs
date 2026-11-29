// NativeAOT launch surface: the native host dlopens lib<stem>.so and calls
// openharmony_app_main directly; there is no hostfxr/managed assembly load on
// the AOT route. Keep the JIT entry point (Program.Main) and route both to Run.
#if OPENHARMONY_AOT
using System;
using System.Runtime.InteropServices;

namespace DynamicHapProbe;

public static class AotEntryPoint
{
    [UnmanagedCallersOnly(EntryPoint = "openharmony_app_main")]
    public static int Main(IntPtr payload)
    {
        return Program.Run();
    }
}
#endif
