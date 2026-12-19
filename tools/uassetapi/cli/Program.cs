using Newtonsoft.Json;
using System.Globalization;
using UAssetAPI;
using UAssetAPI.ExportTypes;
using UAssetAPI.PropertyTypes.Objects;
using UAssetAPI.PropertyTypes.Structs;
using UAssetAPI.UnrealTypes;
using UAssetAPI.Unversioned;
using System.Text;


if (args.Length > 0 && args[0] == "probe") {
    var asm = typeof(UAsset).Assembly;
    var names = args.Length > 1 ? new[] { args[1] } : new[] { "UAssetAPI.Unversioned.Usmap", "UAssetAPI.UAsset" };
    foreach (var name in names) {
        var ty = asm.GetType(name);
        Console.WriteLine("== " + name + " ==");
        if (ty == null) { Console.WriteLine("not found"); continue; }
        foreach (var c in ty.GetConstructors()) Console.WriteLine("ctor: " + c);
        foreach (var m in ty.GetMethods(System.Reflection.BindingFlags.Public | System.Reflection.BindingFlags.Static | System.Reflection.BindingFlags.Instance | System.Reflection.BindingFlags.DeclaredOnly)) Console.WriteLine("method: " + m);
        foreach (var p in ty.GetProperties(System.Reflection.BindingFlags.Public | System.Reflection.BindingFlags.NonPublic | System.Reflection.BindingFlags.Instance)) Console.WriteLine("prop: " + p.PropertyType.FullName + " " + p.Name + " (" + p.DeclaringType.Name + ")");
        foreach (var f in ty.GetFields(System.Reflection.BindingFlags.Public | System.Reflection.BindingFlags.NonPublic | System.Reflection.BindingFlags.Instance)) Console.WriteLine("field: " + f.FieldType.FullName + " " + f.Name + " (" + f.DeclaringType.Name + ")");
        Console.WriteLine("alltypes: " + string.Join(" | ", asm.GetTypes().Where(t => t.Name.Contains("StringTable")).Select(t => t.FullName)));
    }
    return 0;
}

if (args.Length < 2) {
    Console.Error.WriteLine("usage: uacli tojson <a.uasset> [out.json] [usmap] | fromjson <a.json> <out.uasset> [usmap]");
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
            if (args.Length < 3) { Console.Error.WriteLine("usage: fromjson <in.json> <out.uasset> [usmap]"); return 2; }
            var asset = UAsset.DeserializeJson(File.ReadAllText(args[1]));
            if (args.Length > 3 && !string.IsNullOrWhiteSpace(args[3]))
                asset.Mappings = new Usmap(args[3]);
            WriteAndVerify(asset, args[2]);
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
            EnsureFinite(val, "setfloat " + prop, false, asset.IsUnversioned);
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
            WriteAndVerify(asset, outPath);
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
            if (!isBool) EnsureFinite(fv, "settabledata " + field, false, asset2.IsUnversioned);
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
            WriteAndVerify(asset2, outPath2);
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
            WriteAndVerify(assetD, outD);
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
            bool isIntC = !isBoolC && !rawC.Contains(".") && !rawC.Contains("e") && !rawC.Contains("E");
            bool bvC = rawC == "true";
            int ivC = 0; float fvC = 0f;
            if (isIntC) ivC = int.Parse(rawC, CultureInfo.InvariantCulture);
            else if (!isBoolC) fvC = float.Parse(rawC, CultureInfo.InvariantCulture);
            UAsset assetC;
            if (args.Length > 6 && !string.IsNullOrWhiteSpace(args[6]))
                assetC = new UAsset(srcC, EngineVersion.VER_UE5_3, new Usmap(args[6]), 0);
            else
                assetC = new UAsset(srcC, EngineVersion.VER_UE5_3);
            if (!isBoolC && !isIntC) EnsureFinite(fvC, "setcell " + fieldC, false, assetC.IsUnversioned);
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
            WriteAndVerify(assetC, outC);
            Console.WriteLine("row=" + rowName + " field=" + fieldC + " changed=" + changedC + " -> " + outC);
            return 0;
        }
        case "addrows": {
            // addrows <in.uasset> <spec.json> <out.uasset> [usmap]
            if (args.Length < 4) { Console.Error.WriteLine("usage: addrows <in.uasset> <spec.json> <out.uasset> [usmap]"); return 2; }
            var srcA = args[1];
            var specPath = args[2];
            var outA = args[3];
            UAsset assetA;
            if (args.Length > 4 && !string.IsNullOrWhiteSpace(args[4]))
                assetA = new UAsset(srcA, EngineVersion.VER_UE5_3, new Usmap(args[4]), 0);
            else
                assetA = new UAsset(srcA, EngineVersion.VER_UE5_3);
            var specs = JsonConvert.DeserializeObject<List<RowSpec>>(File.ReadAllText(specPath));
            if (specs == null) { Console.Error.WriteLine("bad spec"); return 1; }
            int added = 0, fieldsSet = 0;
            foreach (var ex in assetA.Exports) {
                if (ex is not DataTableExport dteA || dteA.Table == null || dteA.Table.Data == null) continue;
                foreach (var sp in specs) {
                    StructPropertyData? baseRow = null;
                    foreach (var row in dteA.Table.Data) { if (row.Name.ToString() == sp.Base) { baseRow = row; break; } }
                    if (baseRow == null) { Console.Error.WriteLine("base row not found: " + sp.Base); return 1; }
                    var clone = (StructPropertyData)baseRow.Clone();
            clone.Name = new FName(assetA, sp.Name, 0);
                    clone.Value = DeepCopy(baseRow.Value);
                    if (sp.Set != null) {
                        foreach (var kv in sp.Set) {
                            var pd = clone.Value.Find(x => x.Name.ToString() == kv.Key);
                            if (pd == null) { Console.Error.WriteLine("field not in row " + sp.Name + ": " + kv.Key); return 1; }
            fieldsSet += ApplyValue(pd, kv.Value, assetA.IsUnversioned);
                        }
                    }
                    dteA.Table.Data.Add(clone);
                    added++;
                }
            }
            if (added == 0) { Console.Error.WriteLine("no DataTableExport found"); return 1; }
            WriteAndVerify(assetA, outA);
            Console.WriteLine("added=" + added + " fieldWrites=" + fieldsSet + " -> " + outA);
            return 0;
        }
        case "addname": {
            // addname <in.uasset> <cdoExportName> <propName> <value1[,value2...]> <out.uasset> [usmap]
            if (args.Length < 6) { Console.Error.WriteLine("usage: addname <in.uasset> <cdoExport> <prop> <v1[,v2..]> <out.uasset> [usmap]"); return 2; }
            var srcN = args[1];
            var expName = args[2];
            var propN = args[3];
            var values = args[4].Split(',');
            var outN = args[5];
            UAsset assetN;
            if (args.Length > 6 && !string.IsNullOrWhiteSpace(args[6]))
                assetN = new UAsset(srcN, EngineVersion.VER_UE5_3, new Usmap(args[6]), 0);
            else
                assetN = new UAsset(srcN, EngineVersion.VER_UE5_3);
            NormalExport? target = null;
            foreach (var ex in assetN.Exports) {
                if (ex is NormalExport ne && ne.ObjectName.ToString() == expName) { target = ne; break; }
            }
            if (target == null) { Console.Error.WriteLine("export not found: " + expName); return 1; }
            ArrayPropertyData? arr = null;
            foreach (var pd in target.Data) { if (pd.Name.ToString() == propN && pd is ArrayPropertyData a) { arr = a; break; } }
            if (arr == null) { Console.Error.WriteLine("array prop not found: " + propN); return 1; }
            var current = new List<PropertyData>(arr.Value);
            int addedN = 0;
            foreach (var v in values) {
                bool exists = false;
                foreach (var e in current) { if (e is NamePropertyData nn && nn.Value.ToString() == v) { exists = true; break; } }
                if (exists) continue;
                var npd = new NamePropertyData(FName.DefineDummy(assetN, current.Count.ToString(CultureInfo.InvariantCulture), 0));
                npd.Value = new FName(assetN, v, 0);
                current.Add(npd);
                addedN++;
            }
            if (addedN == 0) { Console.Error.WriteLine("nothing to add (all present)"); return 1; }
            arr.Value = current.ToArray();
            WriteAndVerify(assetN, outN);
            Console.WriteLine("export=" + target.ObjectName + " prop=" + propN + " added=" + addedN + " total=" + current.Count + " -> " + outN);
            return 0;
        }
        case "mulprops": {
            // mulprops <in.uasset> <cdoExportName> <spec.json> <out.uasset> [usmap]
            if (args.Length < 5) { Console.Error.WriteLine("usage: mulprops <in.uasset> <cdoExport> <spec.json> <out.uasset> [usmap]"); return 2; }
            var srcM = args[1];
            var expM = args[2];
            var specM = args[3];
            var outM = args[4];
            var factors = JsonConvert.DeserializeObject<Dictionary<string, double>>(File.ReadAllText(specM));
            if (factors == null) { Console.Error.WriteLine("bad spec"); return 1; }
            UAsset assetM;
            if (args.Length > 5 && !string.IsNullOrWhiteSpace(args[5]))
                assetM = new UAsset(srcM, EngineVersion.VER_UE5_3, new Usmap(args[5]), 0);
            else
                assetM = new UAsset(srcM, EngineVersion.VER_UE5_3);
            NormalExport? targetM = null;
            foreach (var ex in assetM.Exports) { if (ex is NormalExport n && n.ObjectName.ToString() == expM) { targetM = n; break; } }
            if (targetM == null) { Console.Error.WriteLine("export not found: " + expM); return 1; }
            foreach (var factor in factors.Values) EnsureFinite(factor, "mulprops factor", false, assetM.IsUnversioned);
            int changedM = 0;
            foreach (var pd in targetM.Data) {
                var nm = pd.Name.ToString();
                if (!factors.ContainsKey(nm)) continue;
                double f = factors[nm];
                if (pd is FloatPropertyData fpM) { var nv = (float)(fpM.Value * f); EnsureFinite(nv, "mulprops " + nm, false, assetM.IsUnversioned); fpM.Value = nv; changedM++; }
                else if (pd is DoublePropertyData dpM) { var nv = dpM.Value * f; EnsureFinite(nv, "mulprops " + nm, false, assetM.IsUnversioned); dpM.Value = nv; changedM++; }
            }
            if (changedM == 0) { Console.Error.WriteLine("no matching float props"); return 1; }
            WriteAndVerify(assetM, outM);
            Console.WriteLine("export=" + targetM.ObjectName + " changed=" + changedM + " -> " + outM);
            return 0;
        }
        case "setrowtext": {
            // setrowtext <in.uasset> <row> <field> <value> <out.uasset> [usmap] [civ]
            if (args.Length < 6) { Console.Error.WriteLine("usage: setrowtext <in> <row> <field> <value> <out> [usmap] [civ]"); return 2; }
            var srcT = args[1]; var rowT = args[2]; var fldT = args[3]; var valT = args[4]; var outT = args[5];
            string? usmapT = args.Length > 6 && !string.IsNullOrWhiteSpace(args[6]) ? args[6] : null;
            string? civT = args.Length > 7 ? args[7] : null;
            UAsset assetT = usmapT != null ? new UAsset(srcT, EngineVersion.VER_UE5_3, new Usmap(usmapT), 0) : new UAsset(srcT, EngineVersion.VER_UE5_3);
            int chT = 0; bool seenT = false;
            foreach (var ex in assetT.Exports) {
                if (ex is not DataTableExport dteT || dteT.Table == null || dteT.Table.Data == null) continue;
                foreach (var row in dteT.Table.Data) {
                    if (row.Name.ToString() != rowT) continue;
                    seenT = true;
                    foreach (var pd in row.Value) {
                        if (pd.Name.ToString() != fldT || pd is not TextPropertyData tp) continue;
                        NormalizeTextBase(tp, valT, civT);
                        chT++;
                    }
                }
            }
            if (!seenT) { Console.Error.WriteLine("row not found: " + rowT); return 1; }
            if (chT == 0) { Console.Error.WriteLine("text field not found: " + fldT); return 1; }
            WriteAndVerify(assetT, outT);
            Console.WriteLine("row=" + rowT + " field=" + fldT + " changed=" + chT + " -> " + outT);
            return 0;
        }
        case "addstrtable": {
            // addstrtable <in.uasset> <entries.json> <out.uasset> [usmap]
            if (args.Length < 4) { Console.Error.WriteLine("usage: addstrtable <in> <entries.json> <out> [usmap]"); return 2; }
            var srcS = args[1]; var specS = args[2]; var outS = args[3];
            string? usmapS = args.Length > 4 && !string.IsNullOrWhiteSpace(args[4]) ? args[4] : null;
            UAsset assetS = usmapS != null ? new UAsset(srcS, EngineVersion.VER_UE5_3, new Usmap(usmapS), 0) : new UAsset(srcS, EngineVersion.VER_UE5_3);
            var entries = JsonConvert.DeserializeObject<Dictionary<string, string>>(File.ReadAllText(specS));
            if (entries == null) { Console.Error.WriteLine("bad spec"); return 1; }
            int nS = 0;
            foreach (var ex in assetS.Exports) {
                if (ex is not StringTableExport ste || ste.Table == null) continue;
                var mapType = ste.Table.GetType();
                var idx = mapType.GetProperty("Item", new[] { typeof(FString) });
                var addM = mapType.GetMethod("Add", new[] { typeof(FString), typeof(FString) });
                Console.WriteLine("mapType=" + mapType.FullName + " indexer=" + (idx != null) + " add=" + (addM != null));
                foreach (var kv in entries) {
                    var kF = MakeFString(kv.Key);
                    var vF = MakeFString(kv.Value);
                    if (addM != null) addM.Invoke(ste.Table, new object[] { kF, vF });
                    else if (idx != null) idx.SetValue(ste.Table, vF, new object[] { kF });
                    else { Console.Error.WriteLine("no way to add"); return 1; }
                    nS++;
                }
            }
            if (nS == 0) { Console.Error.WriteLine("no StringTableExport found"); return 1; }
            WriteAndVerify(assetS, outS);
            Console.WriteLine("added=" + nS + " -> " + outS);
            return 0;
        }
        case "setrowfields": {
            // setrowfields <in.uasset> <spec.json> <out.uasset> [usmap]
            if (args.Length < 4) { Console.Error.WriteLine("usage: setrowfields <in> <spec.json> <out> [usmap]"); return 2; }
            var srcF = args[1]; var specF = args[2]; var outF = args[3];
            string? usmapF = args.Length > 4 && !string.IsNullOrWhiteSpace(args[4]) ? args[4] : null;
            UAsset assetF = usmapF != null ? new UAsset(srcF, EngineVersion.VER_UE5_3, new Usmap(usmapF), 0) : new UAsset(srcF, EngineVersion.VER_UE5_3);
            var specObj = JsonConvert.DeserializeObject<Dictionary<string, Dictionary<string, RowFieldSpec>>>(File.ReadAllText(specF));
            if (specObj == null) { Console.Error.WriteLine("bad spec"); return 1; }
            int changedF = 0; int fieldsN = 0; var missed = new List<string>();
            foreach (var ex in assetF.Exports) {
                if (ex is not DataTableExport dteF || dteF.Table == null || dteF.Table.Data == null) continue;
                foreach (var row in dteF.Table.Data) {
                    var rn = row.Name.ToString();
                    if (!specObj.ContainsKey(rn)) continue;
                    foreach (var kv in specObj[rn]) {
                        PropertyData? hit = null;
                        foreach (var pd in row.Value) if (pd.Name.ToString() == kv.Key) { hit = pd; break; }
                        if (hit is not TextPropertyData) {
                            if (hit != null && kv.Value.Value != null) {
                                int w = ApplyValue(hit, kv.Value.Value, assetF.IsUnversioned);
                                if (w > 0) { fieldsN += w; changedF++; }
                                else missed.Add(rn + "." + kv.Key);
                            } else {
                                missed.Add(rn + "." + kv.Key);
                            }
                            continue;
                        }
                        var tp = (TextPropertyData)hit;
                        if (kv.Value.History == "None") {
                            ClearTextNone(tp);
                        } else if (kv.Value.Value != null) {
                            NormalizeTextBase(tp, kv.Value.Value, kv.Value.Civ);
                        } else {
                            if (kv.Value.Civ != null) tp.CultureInvariantString = MakeFString(kv.Value.Civ);
                            if (kv.Value.Literal) NormalizeTextBase(tp, tp.Value?.ToString() ?? "", kv.Value.Civ);
                        }
                        changedF++;
                    }
                }
            }
            if (missed.Count > 0) Console.Error.WriteLine("missed: " + string.Join(",", missed));
            if (changedF == 0) { Console.Error.WriteLine("nothing changed"); return 1; }
            WriteAndVerify(assetF, outF);
            Console.WriteLine("changed=" + changedF + " numericWrites=" + fieldsN + " -> " + outF);
            return 0;
        }
        case "setnamearray": {
            // setnamearray <in.uasset> <cdoExportName> <propName> <v1[,v2..]> <out.uasset> [usmap]
            if (args.Length < 6) { Console.Error.WriteLine("usage: setnamearray <in> <cdoExport> <prop> <v1[,v2..]> <out> [usmap]"); return 2; }
            var srcR = args[1]; var expR = args[2]; var propR = args[3]; var valsR = args[4].Split(','); var outR = args[5];
            string? usmapR = args.Length > 6 && !string.IsNullOrWhiteSpace(args[6]) ? args[6] : null;
            UAsset assetR = usmapR != null ? new UAsset(srcR, EngineVersion.VER_UE5_3, new Usmap(usmapR), 0) : new UAsset(srcR, EngineVersion.VER_UE5_3);
            NormalExport? targetR = null;
            foreach (var ex in assetR.Exports) { if (ex is NormalExport ne && ne.ObjectName.ToString() == expR) { targetR = ne; break; } }
            if (targetR == null) { Console.Error.WriteLine("export not found: " + expR); return 1; }
            ArrayPropertyData? arrR = null;
            foreach (var pd in targetR.Data) { if (pd.Name.ToString() == propR && pd is ArrayPropertyData a) { arrR = a; break; } }
            if (arrR == null) { Console.Error.WriteLine("array prop not found: " + propR); return 1; }
            var listR = new List<PropertyData>();
            int idxR = 0;
            foreach (var v in valsR) {
                var npd = new NamePropertyData(FName.DefineDummy(assetR, (idxR++).ToString(CultureInfo.InvariantCulture), 0));
                npd.Value = new FName(assetR, v, 0);
                listR.Add(npd);
            }
            arrR.Value = listR.ToArray();
            WriteAndVerify(assetR, outR);
            Console.WriteLine("export=" + targetR.ObjectName + " prop=" + propR + " replaced=" + valsR.Length + " -> " + outR);
            return 0;
        }
        case "setstructtext": {
            // setstructtext <in.uasset> <cdoExport> <structProp> <subField> <value> <out> [usmap]
            if (args.Length < 7) { Console.Error.WriteLine("usage: setstructtext <in> <cdoExport> <structProp> <subField> <value> <out> [usmap]"); return 2; }
            var srcX = args[1]; var expX = args[2]; var stX = args[3]; var subX = args[4]; var valX = args[5]; var outX = args[6];
            string? usmapX = args.Length > 7 && !string.IsNullOrWhiteSpace(args[7]) ? args[7] : null;
            UAsset assetX = usmapX != null ? new UAsset(srcX, EngineVersion.VER_UE5_3, new Usmap(usmapX), 0) : new UAsset(srcX, EngineVersion.VER_UE5_3);
            NormalExport? tgtX = null;
            foreach (var ex in assetX.Exports) { if (ex is NormalExport ne && ne.ObjectName.ToString() == expX) { tgtX = ne; break; } }
            if (tgtX == null) { Console.Error.WriteLine("export not found: " + expX); return 1; }
            StructPropertyData? spX = null;
            foreach (var pd in tgtX.Data) { if (pd.Name.ToString() == stX && pd is StructPropertyData s) { spX = s; break; } }
            if (spX == null) { Console.Error.WriteLine("struct prop not found: " + stX); return 1; }
            int hitX = 0;
            foreach (var c in spX.Value) {
                if (c.Name.ToString() != subX || c is not TextPropertyData tpX) continue;
                NormalizeTextBase(tpX, valX, valX);
                hitX++;
            }
            if (hitX == 0) { Console.Error.WriteLine("sub field not found: " + subX); return 1; }
            WriteAndVerify(assetX, outX);
            Console.WriteLine("export=" + tgtX.ObjectName + " " + stX + "." + subX + "=" + valX + " -> " + outX);
            return 0;
        }
        case "usmapquery": {
            // usmapquery <big.usmap> <nameSubstring>
            if (args.Length < 3) { Console.Error.WriteLine("usage: usmapquery <usmap> <nameSubstring>"); return 2; }
            var uq = new Usmap(args[1]);
            var sub = args[2];
            foreach (var f in typeof(Usmap).GetFields(System.Reflection.BindingFlags.Public | System.Reflection.BindingFlags.NonPublic | System.Reflection.BindingFlags.Instance)) {
                if (!f.FieldType.IsGenericType) continue;
                var ga = f.FieldType.GetGenericArguments();
                if (ga[0] != typeof(string)) continue;
                if (f.GetValue(uq) is not System.Collections.IDictionary dq) continue;
                foreach (System.Collections.DictionaryEntry de in dq) {
                    var key = de.Key as string ?? "";
                    if (!key.Contains(sub)) continue;
                    Console.WriteLine("== " + key);
                    var sv = de.Value;
                    if (sv == null) continue;
                    object? propsObj = null;
                    var pp = sv.GetType().GetProperty("Properties");
                    if (pp != null) propsObj = pp.GetValue(sv);
                    if (propsObj == null) {
                        var pf = sv.GetType().GetField("properties", System.Reflection.BindingFlags.NonPublic | System.Reflection.BindingFlags.Instance | System.Reflection.BindingFlags.Public);
                        if (pf != null) propsObj = pf.GetValue(sv);
                    }
                    var superF = sv.GetType().GetField("SuperType");
                    if (superF != null) Console.WriteLine("   super: " + superF.GetValue(sv));
                    if (propsObj is System.Collections.IEnumerable pe2) {
                        foreach (var pv in pe2) {
                            var nf = pv!.GetType().GetProperty("Value");
                            var val = nf != null ? nf.GetValue(pv) : pv;
                            var nm = val!.GetType().GetField("Name");
                            var pname = nm != null ? nm.GetValue(val) : "?";
                            var pdataF = val.GetType().GetField("PropertyData");
                            var pdata = pdataF != null ? pdataF.GetValue(val) : null;
                            Console.WriteLine("   " + pname + " : " + (pdata != null ? pdata.GetType().Name : "?"));
                        }
                    }
                }
            }
            return 0;
        }
        case "usmapprops": {
            // usmapprops <usmap> <propNameSubstring>
            if (args.Length < 3) { Console.Error.WriteLine("usage: usmapprops <usmap> <propSubstr>"); return 2; }
            var up = new Usmap(args[1]);
            var needle = args[2];
            foreach (var f in typeof(Usmap).GetFields(System.Reflection.BindingFlags.Public | System.Reflection.BindingFlags.NonPublic | System.Reflection.BindingFlags.Instance)) {
                if (!f.FieldType.IsGenericType) continue;
                if (f.FieldType.GetGenericArguments()[0] != typeof(string)) continue;
                if (f.GetValue(up) is not System.Collections.IDictionary d) continue;
                foreach (System.Collections.DictionaryEntry de in d) {
                    var schemaName = de.Key as string ?? "";
                    var sv = de.Value;
                    if (sv == null) continue;
                    object? propsObj = null;
                    var pp = sv.GetType().GetProperty("Properties");
                    if (pp != null) propsObj = pp.GetValue(sv);
                    if (propsObj == null) {
                        var pf = sv.GetType().GetField("properties", System.Reflection.BindingFlags.NonPublic | System.Reflection.BindingFlags.Instance | System.Reflection.BindingFlags.Public);
                        if (pf != null) propsObj = pf.GetValue(sv);
                    }
                    if (propsObj is not System.Collections.IEnumerable props) continue;
                    foreach (var pv in props) {
                        var val = pv!.GetType().GetProperty("Value")?.GetValue(pv) ?? pv;
                        var nm = val.GetType().GetField("Name")?.GetValue(val) as string;
                        if (nm != null && nm.Contains(needle)) Console.WriteLine(schemaName + " :: " + nm);
                    }
                }
            }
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


static List<PropertyData> DeepCopy(List<PropertyData> src) {
    var dst = new List<PropertyData>();
    foreach (var p in src) dst.Add(DeepCopyOne(p));
    return dst;
}
static FString MakeFString(string s) {
    bool ascii = s.All(ch => ch <= 0x7F);
    return new FString(s, ascii ? Encoding.ASCII : Encoding.Unicode);
}
static void NormalizeTextBase(TextPropertyData tp, string value, string? civ) {
    tp.HistoryType = TextHistoryType.Base;
    tp.Value = MakeFString(value);
    tp.CultureInvariantString = MakeFString(civ ?? "");
    tp.Namespace = MakeFString("");
    tp.TableId = new FName();
}
static void ClearTextNone(TextPropertyData tp) {
    tp.HistoryType = TextHistoryType.None;
    tp.Value = MakeFString("");
    tp.CultureInvariantString = MakeFString("");
    tp.Namespace = MakeFString("");
    tp.TableId = new FName();
}
static void EnsureFinite(double value, string what, bool forceNonZero, bool unversioned) {
    if (double.IsNaN(value) || double.IsInfinity(value)) throw new InvalidOperationException(what + ": 非有限浮点值");
    if (value == 0.0 && (forceNonZero || unversioned)) throw new InvalidOperationException(what + ": Unversioned 资产禁止写入浮点0");
}
static void WriteAndVerify(UAsset asset, string outPath) {
    var dir = Path.GetDirectoryName(Path.GetFullPath(outPath)) ?? ".";
    var stem = Path.GetFileNameWithoutExtension(outPath);
    var ext = Path.GetExtension(outPath);
    var tag = Guid.NewGuid().ToString("N").Substring(0, 8);
    var tmpAsset = Path.Combine(dir, $"{stem}.tmp_{tag}{ext}");
    var tmpUexp = Path.ChangeExtension(tmpAsset, ".uexp");
    var outUexp = Path.ChangeExtension(outPath, ".uexp");
    try {
        asset.Write(tmpAsset);
        UAsset check = asset.Mappings != null
            ? new UAsset(tmpAsset, EngineVersion.VER_UE5_3, asset.Mappings, 0)
            : new UAsset(tmpAsset, EngineVersion.VER_UE5_3);
        if (check.Exports.Count != asset.Exports.Count || check.Imports.Count != asset.Imports.Count)
            throw new InvalidOperationException("写后重读自验失败: Export/Import 数量不一致");
        File.Move(tmpAsset, outPath, true);
        if (File.Exists(tmpUexp)) File.Move(tmpUexp, outUexp, true);
    } finally {
        try { if (File.Exists(tmpAsset)) File.Delete(tmpAsset); } catch { }
        try { if (File.Exists(tmpUexp)) File.Delete(tmpUexp); } catch { }
    }
}
static PropertyData DeepCopyOne(PropertyData p) {
    var c = (PropertyData)p.Clone();
    if (p is StructPropertyData sp && c is StructPropertyData spc) spc.Value = DeepCopy(sp.Value);
    else if (p is ArrayPropertyData ap && c is ArrayPropertyData apc) apc.Value = ap.Value.Select(DeepCopyOne).ToArray();
    else if (p is SetPropertyData st && c is SetPropertyData stc) stc.Value = st.Value.Select(DeepCopyOne).ToArray();
    else if (p is MapPropertyData mp && c is MapPropertyData mpc) {
        var clonedMap = new TMap<PropertyData, PropertyData>();
        foreach (var kv in mp.Value) clonedMap.Add(DeepCopyOne(kv.Key), DeepCopyOne(kv.Value));
        mpc.Value = clonedMap;
    }
    return c;
}
static int ApplyValue(PropertyData pd, string raw, bool unversioned) {
    if (pd is BoolPropertyData bp) {
        if (raw == "true") { bp.Value = true; return 1; }
        if (raw == "false") { bp.Value = false; return 1; }
        throw new FormatException("invalid bool for " + pd.Name + ": " + raw);
    }
    if (pd is IntPropertyData ip) { ip.Value = int.Parse(raw, CultureInfo.InvariantCulture); return 1; }
    if (pd is Int64PropertyData i64) { i64.Value = long.Parse(raw, CultureInfo.InvariantCulture); return 1; }
    if (pd is BytePropertyData byp) { byp.Value = byte.Parse(raw, CultureInfo.InvariantCulture); return 1; }
    if (pd is FloatPropertyData fp) { var v = float.Parse(raw, CultureInfo.InvariantCulture); EnsureFinite(v, "setrowfields " + pd.Name, false, unversioned); fp.Value = v; return 1; }
    if (pd is DoublePropertyData dp) { var v = double.Parse(raw, CultureInfo.InvariantCulture); EnsureFinite(v, "setrowfields " + pd.Name, false, unversioned); dp.Value = v; return 1; }
    return 0;
}
class RowSpec { public string Name = ""; public string Base = ""; public Dictionary<string, string>? Set; }
class RowFieldSpec { public string? Value; public string? Civ; public bool Literal; public string? History; }
