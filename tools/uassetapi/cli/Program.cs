using Newtonsoft.Json;
using System.Globalization;
using UAssetAPI;
using UAssetAPI.ExportTypes;
using UAssetAPI.PropertyTypes.Objects;
using UAssetAPI.PropertyTypes.Structs;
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
        case "settabledata": {
            // settabledata <in.uasset> <field> <value> <out.uasset> [usmap]
            if (args.Length < 5) { Console.Error.WriteLine("usage: settabledata <in.uasset> <field> <true|false|number> <out.uasset> [usmap]"); return 2; }
            var src2 = args[1];
            var field = args[2];
            var raw = args[3];
            var outPath2 = args[4];
            bool isBool = raw == "true" || raw == "false";
            bool bv = raw == "true";
            float fv = 0f;
            if (!isBool) fv = float.Parse(raw, CultureInfo.InvariantCulture);
            UAsset asset2;
            if (args.Length > 5 && !string.IsNullOrWhiteSpace(args[5]))
                asset2 = new UAsset(src2, EngineVersion.VER_UE5_3, new Usmap(args[5]), 0);
            else
                asset2 = new UAsset(src2, EngineVersion.VER_UE5_3);
            int rows = 0, changed2 = 0;
            foreach (var ex in asset2.Exports) {
                if (ex is not DataTableExport dte || dte.Table == null || dte.Table.Data == null) continue;
                foreach (var row in dte.Table.Data) {
                    rows++;
                    if (row.Value == null) continue;
                    foreach (var pd in row.Value) {
                        if (pd.Name.ToString() != field) continue;
                        if (isBool && pd is BoolPropertyData bp) { bp.Value = bv; changed2++; }
                        else if (!isBool && pd is FloatPropertyData fp2) { fp2.Value = fv; changed2++; }
                        else if (!isBool && pd is DoublePropertyData dp2) { dp2.Value = fv; changed2++; }
                    }
                }
            }
            if (changed2 == 0) { Console.Error.WriteLine("field not found in table: " + field); return 1; }
            asset2.Write(outPath2);
            Console.WriteLine("rows=" + rows + " changed=" + changed2 + " -> " + outPath2);
            return 0;
        }
        case "delrows": {
            // delrows <in.uasset> <namePrefix> <out.uasset> [usmap]
            if (args.Length < 4) { Console.Error.WriteLine("usage: delrows <in.uasset> <namePrefix> <out.uasset> [usmap]"); return 2; }
            var srcD = args[1];
            var prefix = args[2];
            var outD = args[3];
            UAsset assetD;
            if (args.Length > 4 && !string.IsNullOrWhiteSpace(args[4]))
                assetD = new UAsset(srcD, EngineVersion.VER_UE5_3, new Usmap(args[4]), 0);
            else
                assetD = new UAsset(srcD, EngineVersion.VER_UE5_3);
            int removed = 0, kept = 0;
            foreach (var ex in assetD.Exports) {
                if (ex is not DataTableExport dte2 || dte2.Table == null || dte2.Table.Data == null) continue;
                var rows2 = new List<StructPropertyData>();
                foreach (var row2 in dte2.Table.Data) {
                    if (row2.Name.ToString().StartsWith(prefix)) { removed++; continue; }
                    rows2.Add(row2); kept++;
                }
                dte2.Table.Data = rows2;
            }
            assetD.Write(outD);
            Console.WriteLine("kept=" + kept + " removed=" + removed + " -> " + outD);
            return 0;
        }
        case "listrows": {
            // listrows <in.uasset> [usmap]  -> 每行: 行名 -> Archetype 导入名
            var srcL = args[1];
            UAsset assetL;
            if (args.Length > 2 && !string.IsNullOrWhiteSpace(args[2]))
                assetL = new UAsset(srcL, EngineVersion.VER_UE5_3, new Usmap(args[2]), 0);
            else
                assetL = new UAsset(srcL, EngineVersion.VER_UE5_3);
            foreach (var ex in assetL.Exports) {
                if (ex is not DataTableExport dtl || dtl.Table == null || dtl.Table.Data == null) continue;
                foreach (var row in dtl.Table.Data) {
                    string arch = "?";
                    if (row.Value != null) {
                        foreach (var pd in row.Value) {
                            if (pd.Name.ToString() != "Archetype" || pd is not ObjectPropertyData op) continue;
                            int v = op.Value.Index;
                            if (v < 0) { var imp = assetL.Imports[-v - 1]; arch = imp.ObjectName.ToString(); }
                            else if (v > 0) { var e2 = assetL.Exports[v - 1]; arch = e2.ObjectName.ToString(); }
                        }
                    }
                    Console.WriteLine(row.Name.ToString() + " -> " + arch);
                }
            }
            return 0;
        }
        case "setcell": {
            // setcell <in.uasset> <rowName> <field> <value> <out.uasset> [usmap]
            if (args.Length < 6) { Console.Error.WriteLine("usage: setcell <in.uasset> <row> <field> <value> <out.uasset> [usmap]"); return 2; }
            var srcC = args[1]; var rowName = args[2]; var fieldC = args[3]; var rawC = args[4]; var outC = args[5];
            bool isBoolC = rawC == "true" || rawC == "false";
            bool isIntC = !isBoolC && !rawC.Contains(".");
            bool bvC = rawC == "true";
            int ivC = 0; float fvC = 0f;
            if (isIntC) ivC = int.Parse(rawC, CultureInfo.InvariantCulture);
            else if (!isBoolC) fvC = float.Parse(rawC, CultureInfo.InvariantCulture);
            UAsset assetC;
            if (args.Length > 6 && !string.IsNullOrWhiteSpace(args[6]))
                assetC = new UAsset(srcC, EngineVersion.VER_UE5_3, new Usmap(args[6]), 0);
            else
                assetC = new UAsset(srcC, EngineVersion.VER_UE5_3);
            int changedC = 0; bool rowSeen = false;
            foreach (var ex in assetC.Exports) {
                if (ex is not DataTableExport dtc || dtc.Table == null || dtc.Table.Data == null) continue;
                foreach (var row in dtc.Table.Data) {
                    if (row.Name.ToString() != rowName || row.Value == null) continue;
                    rowSeen = true;
                    foreach (var pd in row.Value) {
                        if (pd.Name.ToString() != fieldC) continue;
                        if (isBoolC && pd is BoolPropertyData bpc) { bpc.Value = bvC; changedC++; }
                        else if (isIntC && pd is IntPropertyData ipc) { ipc.Value = ivC; changedC++; }
                        else if (isIntC && pd is Int64PropertyData i64c) { i64c.Value = ivC; changedC++; }
                        else if (!isIntC && !isBoolC && pd is FloatPropertyData fpc) { fpc.Value = fvC; changedC++; }
                        else if (!isIntC && !isBoolC && pd is DoublePropertyData dpc) { dpc.Value = fvC; changedC++; }
                    }
                }
            }
            if (!rowSeen) { Console.Error.WriteLine("row not found: " + rowName); return 1; }
            if (changedC == 0) { Console.Error.WriteLine("field not found in row: " + fieldC); return 1; }
            assetC.Write(outC);
            Console.WriteLine("row=" + rowName + " field=" + fieldC + " changed=" + changedC + " -> " + outC);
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
