using Newtonsoft.Json;
using UAssetAPI;
using UAssetAPI.UnrealTypes;

if (args.Length < 2) {
    Console.Error.WriteLine("usage: uacli tojson <a.uasset> [out.json] | fromjson <a.json> <out.uasset>");
    return 2;
}
try {
    switch (args[0]) {
        case "tojson": {
            var src = args[1];
            var outPath = args.Length > 2 ? args[2] : Path.ChangeExtension(src, ".json");
            var asset = new UAsset(src, EngineVersion.VER_UE5_3);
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
