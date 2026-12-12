using Newtonsoft.Json;
using UAssetAPI;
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
        default:
            Console.Error.WriteLine("unknown command: " + args[0]);
            return 2;
    }
} catch (Exception ex) {
    Console.Error.WriteLine(ex.GetType().Name + ": " + ex.Message);
    return 1;
}
