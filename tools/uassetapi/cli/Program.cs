using Newtonsoft.Json;
using System.Globalization;
using UAssetAPI;
using UAssetAPI.ExportTypes;
using UAssetAPI.PropertyTypes.Objects;
using UAssetAPI.UnrealTypes;
using UAssetAPI.Unversioned;


if (args.Length > 0 && args[0] == "probe") {
    var asm = typeof(UAsset).Assembly;
    foreach (var name in new[] { "UAssetAPI.Unversioned.Usmap", "UAssetAPI.UAsset" }) {
        var ty = asm.GetType(name);
        Console.WriteLine("== " + name + " ==");
        if (ty == null) { Console.WriteLine("not found"); continue; }
        foreach (var c in ty.GetConstructors()) Console.WriteLine("ctor: " + c);
        foreach (var m in ty.GetMethods(System.Reflection.BindingFlags.Public | System.Reflection.BindingFlags.Static)) Console.WriteLine("static: " + m);
    }
    return 0;
}

if (args.Length < 2) {
    Console.Error.WriteLine("usage: uacli tojson <a.uasset> [out.json] | fromjson <a.json> <out.uasset>");
    return 2;
}
try {
    switch (args[0]) {
        case "tojson": {
            var src = args[1];
            var outPath = args.Length > 2 ? args[2] : Path.ChangeExtension(src, ".json");
            UAsset asset;
            if (args.Length > 3 && !string.IsNullOrWhiteSpace(args[3]))
                asset = new UAsset(src, EngineVersion.VER_UE5_3, new Usmap(args[3]), 0);
            else
                asset = new UAsset(src, EngineVersion.VER_UE5_3);
            File.WriteAllText(outPath, asset.SerializeJson(Formatting.Indented));
            Console.WriteLine(outPath);
            return 0;
        }
        case "fromjson": {
            var asset = UAsset.DeserializeJson(File.ReadAllText(args[1]));
            asset.Write(args[2]);
            Console.WriteLine(args[2]);
            return 0;
        }
        case "setfloat": {
            // setfloat <in.uasset> <propName> <value> <out.uasset> [usmap]
            if (args.Length < 5) { Console.Error.WriteLine("usage: setfloat <in.uasset> <prop> <value> <out.uasset> [usmap]"); return 2; }
            var src = args[1];
            var prop = args[2];
            var val = float.Parse(args[3], CultureInfo.InvariantCulture);
            var outPath = args[4];
            UAsset asset;
            if (args.Length > 5 && !string.IsNullOrWhiteSpace(args[5]))
                asset = new UAsset(src, EngineVersion.VER_UE5_3, new Usmap(args[5]), 0);
            else
                asset = new UAsset(src, EngineVersion.VER_UE5_3);
            int changed = 0;
            foreach (var ex in asset.Exports) {
                if (ex is not NormalExport ne || ne.Data == null) continue;
                foreach (var pd in ne.Data) {
                    if (pd.Name.ToString() != prop) continue;
                    if (pd is FloatPropertyData fp) { fp.Value = val; changed++; }
                    else if (pd is DoublePropertyData dp) { dp.Value = val; changed++; }
                }
            }
            if (changed == 0) { Console.Error.WriteLine("prop not found: " + prop); return 1; }
            asset.Write(outPath);
            Console.WriteLine("changed " + changed + " -> " + outPath);
            return 0;
        }
        default:
            Console.Error.WriteLine("unknown command: " + args[0]);
            return 2;
    }
} catch (Exception ex) {
    Console.Error.WriteLine(ex.GetType().Name + ": " + ex.Message);
    return 1;
}
