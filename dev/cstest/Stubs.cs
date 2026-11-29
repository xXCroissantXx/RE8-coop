// Stubs.cs (dev/cstest only): stand-ins for the REFramework types CoopNet.cs uses, so it builds outside the game.
using System;

namespace REFrameworkNET
{
    public static class API
    {
        public static bool Quiet = true;
        public static void LogInfo(string s) { if (!Quiet) Console.WriteLine("[info] " + s); }
        public static void LogWarning(string s) { if (!Quiet) Console.WriteLine("[warn] " + s); }
        public static void LogError(string s) { Console.WriteLine("[error] " + s); }
    }
}

namespace REFrameworkNET.Attributes
{
    [AttributeUsage(AttributeTargets.Method)] public class PluginEntryPoint : Attribute { }
    [AttributeUsage(AttributeTargets.Method)] public class PluginExitPoint : Attribute { }
}

// REFramework's generated game types include a namespace named "_": with it in scope a discard ("out _") doesn't
// compile in game (CS0118, 2026-11-29). Declared here too, so these tests catch it.
namespace _ { internal static class GameTypesPlaceholder { } }
