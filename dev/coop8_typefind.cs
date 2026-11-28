// coop8_typefind.cs: DEV / BOT-TEST ONLY (never shipped). Finds which game types own methods, by .NET reflection
// over REFramework's generated assemblies (REFramework.NET.application / viacore: one .NET type per game type).
// Query: reframework/data/coop8_typefind_query.txt, one regex per line, matched against method names
// ("m:<regex>") or type full names ("t:<regex>"). Result: coop8_typefind.txt. Touch this file to run again.

using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.IO;
using System.Linq;
using System.Reflection;
using System.Text;
using System.Text.RegularExpressions;
using REFrameworkNET;
using REFrameworkNET.Attributes;

public class Coop8TypeFind
{
    [PluginEntryPoint]
    public static void Main()
    {
        string dataDir = "";
        try
        {
            var exe = Process.GetCurrentProcess().MainModule.FileName;
            dataDir = Path.Combine(Path.GetDirectoryName(exe), "reframework", "data");
            var qpath = Path.Combine(dataDir, "coop8_typefind_query.txt");
            if (!File.Exists(qpath)) return;
            var queries = File.ReadAllLines(qpath).Select(l => l.Trim()).Where(l => l.Length > 2 && !l.StartsWith("#")).ToList();
            var sb = new StringBuilder();
            int scanned = 0;
            // REFramework loads its generated assemblies in their own load context: look in all of them.
            var all = System.Runtime.Loader.AssemblyLoadContext.All.SelectMany(c => c.Assemblies)
                .Concat(AppDomain.CurrentDomain.GetAssemblies()).Distinct().ToList();
            var names = new List<string>();
            foreach (var asm in all)
            {
                var an = asm.GetName().Name ?? "";
                names.Add(an);
                if (an != "application" && an != "viacore") continue;   // the generated game assemblies (2026-11-26: these names)
                Type[] types;
                try { types = asm.GetTypes(); }
                catch (ReflectionTypeLoadException e) { types = e.Types.Where(t => t != null).ToArray(); }
                foreach (var t in types)
                {
                    scanned++;
                    var tn = t.FullName ?? t.Name;
                    foreach (var q in queries)
                    {
                        var kind = q.Substring(0, 2);
                        var rx = new Regex(q.Substring(2), RegexOptions.IgnoreCase);
                        if (kind == "t:" && rx.IsMatch(tn)) sb.Append("TYPE ").Append(tn).Append('\n');
                        // "a:<type regex>": every method of the matching types
                        if (kind == "a:" && rx.IsMatch(tn))
                        {
                            foreach (var m in t.GetMethods(BindingFlags.Public | BindingFlags.NonPublic | BindingFlags.Instance | BindingFlags.Static | BindingFlags.DeclaredOnly))
                                sb.Append(tn).Append("::").Append(m.Name).Append('(')
                                  .Append(string.Join(", ", m.GetParameters().Select(p => p.ParameterType.Name))).Append(") -> ").Append(m.ReturnType.Name).Append('\n');
                            continue;
                        }
                        if (kind != "m:") continue;
                        MethodInfo[] ms;
                        try { ms = t.GetMethods(BindingFlags.Public | BindingFlags.NonPublic | BindingFlags.Instance | BindingFlags.Static | BindingFlags.DeclaredOnly); }
                        catch { continue; }
                        foreach (var m in ms)
                        {
                            if (!rx.IsMatch(m.Name)) continue;
                            var ps = string.Join(", ", m.GetParameters().Select(p => p.ParameterType.Name));
                            sb.Append(tn).Append("::").Append(m.Name).Append('(').Append(ps).Append(") -> ").Append(m.ReturnType.Name).Append('\n');
                        }
                    }
                }
            }
            if (scanned == 0) sb.Append("assemblies seen: ").Append(string.Join(", ", names.Distinct())).Append('\n');
            File.WriteAllText(Path.Combine(dataDir, "coop8_typefind.txt"), $"scanned {scanned} types at {DateTime.Now:HH:mm:ss}\n" + sb);
        }
        catch (Exception e)
        {
            try { File.WriteAllText(Path.Combine(dataDir, "coop8_typefind.txt"), "error: " + e); } catch { }
        }
    }

    [PluginExitPoint]
    public static void OnUnload() { }
}
