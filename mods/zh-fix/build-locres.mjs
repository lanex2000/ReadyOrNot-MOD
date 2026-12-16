#!/usr/bin/env node
// 做什么：读取原版 zh/Game.locres 与 patches.json，生成翻译修正包用的 Game.locres 并回读自验
// 入口：node mods/zh-fix/build-locres.mjs [--src <Game.locres>] [--patches <patches.json>] [--out <Game.locres>]
// 判据：回读后 nsCount/条目数与原版一致；未改 Key 文本不变；已改 Key 等于补丁目标；共享 strIdx 不误伤
// 变更：2026-12-15 初版，按 LocRes v3 Optimized（CRC32 哈希）布局实现
// 踩过：共享 strIdx 不可直接覆写，同值整组原地替换，异值拆分到字符串表末尾；新字符串一律 UTF-16LE

import { existsSync, mkdirSync, readFileSync, writeFileSync } from 'node:fs';
import { dirname, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const LOCRES_MAGIC = '0e147475674a03fc4a15909dc3377f1b';
const scriptDir = dirname(fileURLToPath(import.meta.url));
const repoRoot = resolve(scriptDir, '..', '..');

function parseArgs(argv) {
  const result = {};
  const allowed = new Set(['src', 'patches', 'out']);
  for (let i = 0; i < argv.length; i++) {
    const arg = argv[i];
    if (!arg.startsWith('--')) throw new Error(`未知参数: ${arg}`);
    const eq = arg.indexOf('=');
    const name = eq > 0 ? arg.slice(2, eq) : arg.slice(2);
    const value = eq > 0 ? arg.slice(eq + 1) : argv[++i];
    if (!allowed.has(name)) throw new Error(`未知参数: --${name}`);
    if (value === undefined || value === '') throw new Error(`参数 --${name} 缺少值`);
    result[name] = value;
  }
  return result;
}

function readFString(buf, state) {
  const start = state.pos;
  if (state.pos + 4 > buf.length) throw new Error(`字符串长度头越界 @${state.pos}`);
  const len = buf.readInt32LE(state.pos);
  if (len === -2147483648) throw new Error(`字符串长度非法 @${start}`);
  state.pos += 4;
  if (len === 0) return { text: '', start, end: state.pos, utf16: false };
  if (len > 0) {
    const end = state.pos + len;
    if (end > buf.length) throw new Error(`字符串越界 @${start}`);
    const text = buf.subarray(state.pos, end).toString('latin1').replace(/\0+$/, '');
    state.pos = end;
    return { text, start, end, utf16: false };
  }
  const dataBytes = -len * 2;
  const end = state.pos + dataBytes;
  if (end > buf.length) throw new Error(`字符串越界 @${start}`);
  const text = buf.subarray(state.pos, end).toString('utf16le').replace(/\0+$/, '');
  state.pos = end;
  return { text, start, end, utf16: true };
}

function parseLocres(buf) {
  if (buf.length < 25 || buf.subarray(0, 16).toString('hex') !== LOCRES_MAGIC) {
    throw new Error('不是有效的 LocRes 文件：magic 不匹配');
  }
  const version = buf.readUInt8(16);
  if (version !== 3) throw new Error(`仅支持 LocRes v3 Optimized，当前 version=${version}`);
  const stringTableOffset = Number(buf.readBigInt64LE(17));
  if (!Number.isSafeInteger(stringTableOffset) || stringTableOffset < 25 || stringTableOffset > buf.length) {
    throw new Error(`字符串表偏移非法: ${stringTableOffset}`);
  }
  const entryCount = buf.readInt32LE(25);
  const namespaceCount = buf.readInt32LE(29);
  const state = { pos: 33 };
  const namespaces = [];
  const entries = [];
  for (let i = 0; i < namespaceCount; i++) {
    const namespaceHash = buf.readUInt32LE(state.pos);
    state.pos += 4;
    const namespace = readFString(buf, state).text;
    const keyCount = buf.readInt32LE(state.pos);
    state.pos += 4;
    if (keyCount < 0) throw new Error(`命名空间 ${namespace} 的 Key 数非法: ${keyCount}`);
    const keys = [];
    for (let j = 0; j < keyCount; j++) {
      const keyHash = buf.readUInt32LE(state.pos);
      state.pos += 4;
      const key = readFString(buf, state).text;
      const sourceStringHash = buf.readUInt32LE(state.pos);
      state.pos += 4;
      const strIdxOffset = state.pos;
      const strIdx = buf.readUInt32LE(state.pos);
      state.pos += 4;
      const id = `${namespace}::${key}`;
      const entry = { id, namespace, key, keyHash, sourceStringHash, strIdxOffset, strIdx };
      keys.push(entry);
      entries.push(entry);
    }
    namespaces.push({ namespace, namespaceHash, keys });
  }
  if (state.pos !== stringTableOffset) {
    throw new Error(`索引区结尾 ${state.pos} 与字符串表偏移 ${stringTableOffset} 不一致`);
  }
  if (entries.length !== entryCount) {
    throw new Error(`条目数不一致：头部 ${entryCount}，实际 ${entries.length}`);
  }
  const sp = { pos: stringTableOffset };
  const stringCount = buf.readUInt32LE(sp.pos);
  sp.pos += 4;
  if (stringCount > 0x7fffffff) throw new Error(`字符串表条数非法: ${stringCount}`);
  const strings = [];
  for (let i = 0; i < stringCount; i++) {
    const fstr = readFString(buf, sp);
    const refCount = buf.readUInt32LE(sp.pos);
    sp.pos += 4;
    strings.push({
      text: fstr.text,
      refCount,
      raw: buf.subarray(fstr.start, fstr.end),
    });
  }
  if (sp.pos !== buf.length) {
    throw new Error(`字符串表结尾 ${sp.pos} 与文件长度 ${buf.length} 不一致`);
  }
  const refCounts = new Array(stringCount).fill(0);
  for (const entry of entries) {
    if (entry.strIdx >= stringCount) {
      throw new Error(`Key ${entry.id} 的 strIdx 越界: ${entry.strIdx}`);
    }
    refCounts[entry.strIdx]++;
  }
  for (let i = 0; i < stringCount; i++) {
    if (refCounts[i] !== strings[i].refCount) {
      throw new Error(`字符串 #${i} 的 refCount=${strings[i].refCount}，实际引用=${refCounts[i]}`);
    }
  }
  return { version, stringTableOffset, entryCount, namespaceCount, namespaces, entries, strings };
}

function encodeUtf16FString(text) {
  const body = Buffer.from(text, 'utf16le');
  const head = Buffer.alloc(4);
  head.writeInt32LE(-(text.length + 1), 0);
  return Buffer.concat([head, body, Buffer.alloc(2)]);
}

function loadPatches(patchesPath) {
  const raw = JSON.parse(readFileSync(patchesPath, 'utf8'));
  if (raw === null || typeof raw !== 'object' || Array.isArray(raw)) {
    throw new Error('patches.json 必须是 { "namespace::key": "新文本" } 对象');
  }
  const patches = new Map();
  for (const [id, target] of Object.entries(raw)) {
    if (typeof target !== 'string' || target.length === 0) {
      throw new Error(`补丁 ${id} 的目标文本必须是非空字符串`);
    }
    if (!id.includes('::')) throw new Error(`补丁键缺少 namespace::key 分隔: ${id}`);
    if (target.includes('\u0000')) throw new Error(`补丁 ${id} 的目标文本含内嵌 NUL`);
    patches.set(id, target);
  }
  return patches;
}

function applyPatches(buf, parsed, patches) {
  const entryById = new Map();
  const refsByStrIdx = new Map();
  for (const entry of parsed.entries) {
    if (entryById.has(entry.id)) throw new Error(`源 locres 存在重复 Key: ${entry.id}`);
    entryById.set(entry.id, entry);
    if (!refsByStrIdx.has(entry.strIdx)) refsByStrIdx.set(entry.strIdx, []);
    refsByStrIdx.get(entry.strIdx).push(entry);
  }
  for (const id of patches.keys()) {
    if (!entryById.has(id)) throw new Error(`补丁键在原版 locres 中不存在: ${id}`);
  }
  const workStrings = parsed.strings.map((s) => ({ text: s.text, refCount: s.refCount, raw: s.raw }));
  const outIndex = Buffer.from(buf.subarray(0, parsed.stringTableOffset));
  const touchedStrIdx = new Set();
  for (const id of patches.keys()) touchedStrIdx.add(entryById.get(id).strIdx);
  let inPlaceStrings = 0;
  let appendedStrings = 0;
  let appendedRefs = 0;
  for (const idx of touchedStrIdx) {
    const refs = refsByStrIdx.get(idx);
    const originalText = parsed.strings[idx].text;
    const groups = new Map();
    for (const ref of refs) {
      const finalText = patches.has(ref.id) ? patches.get(ref.id) : originalText;
      if (!groups.has(finalText)) groups.set(finalText, []);
      groups.get(finalText).push(ref);
    }
    if (groups.size === 1) {
      const onlyText = groups.keys().next().value;
      if (onlyText !== originalText) {
        workStrings[idx].text = onlyText;
        workStrings[idx].raw = null;
        inPlaceStrings++;
      }
      continue;
    }
    let keepText = groups.has(originalText) ? originalText : null;
    if (keepText === null) {
      let max = -1;
      for (const [text, group] of groups) {
        if (group.length > max) {
          max = group.length;
          keepText = text;
        }
      }
    }
    const keepGroup = groups.get(keepText);
    workStrings[idx].text = keepText;
    workStrings[idx].refCount = keepGroup.length;
    workStrings[idx].raw = keepText === originalText ? parsed.strings[idx].raw : null;
    for (const [text, group] of groups) {
      if (text === keepText) continue;
      const newIdx = workStrings.length;
      workStrings.push({ text, refCount: group.length, raw: null });
      for (const ref of group) {
        outIndex.writeUInt32LE(newIdx, ref.strIdxOffset);
        appendedRefs++;
      }
      appendedStrings++;
    }
  }
  const chunks = [];
  const countBuf = Buffer.alloc(4);
  countBuf.writeUInt32LE(workStrings.length, 0);
  chunks.push(countBuf);
  for (const s of workStrings) {
    chunks.push(s.raw ?? encodeUtf16FString(s.text));
    const rc = Buffer.alloc(4);
    rc.writeUInt32LE(s.refCount, 0);
    chunks.push(rc);
  }
  return {
    outBuf: Buffer.concat([outIndex, ...chunks]),
    inPlaceStrings,
    appendedStrings,
    appendedRefs,
    finalStringCount: workStrings.length,
  };
}

function verifyReadback(outBuf, srcParsed, patches) {
  const out = parseLocres(outBuf);
  if (out.version !== srcParsed.version) throw new Error('回读 version 不一致');
  if (out.stringTableOffset !== srcParsed.stringTableOffset) throw new Error('回读字符串表偏移不一致');
  if (out.entryCount !== srcParsed.entryCount) throw new Error('回读 entryCount 不一致');
  if (out.namespaceCount !== srcParsed.namespaceCount) throw new Error('回读 namespaceCount 不一致');
  if (out.namespaces.length !== srcParsed.namespaces.length) throw new Error('回读 Namespace 数不一致');
  let changed = 0;
  for (let i = 0; i < srcParsed.namespaces.length; i++) {
    const a = srcParsed.namespaces[i];
    const b = out.namespaces[i];
    if (a.namespace !== b.namespace) throw new Error(`回读 Namespace 不一致 #${i}: ${a.namespace} != ${b.namespace}`);
    if (a.keys.length !== b.keys.length) throw new Error(`回读 Key 数不一致: ${a.namespace}`);
    for (let j = 0; j < a.keys.length; j++) {
      const ea = a.keys[j];
      const eb = b.keys[j];
      if (ea.key !== eb.key) throw new Error(`回读 Key 不一致: ${ea.id} != ${eb.id}`);
      const sourceText = srcParsed.strings[ea.strIdx].text;
      const expected = patches.has(ea.id) ? patches.get(ea.id) : sourceText;
      const actual = out.strings[eb.strIdx].text;
      if (actual !== expected) {
        throw new Error(`回读文本不一致 ${ea.id}: 期望 ${JSON.stringify(expected)} 实际 ${JSON.stringify(actual)}`);
      }
      if (expected !== sourceText) changed++;
    }
  }
  let appended = out.strings.length - srcParsed.strings.length;
  if (appended < 0) throw new Error('回读字符串表条数减少');
  return { changed, appended };
}

function main() {
  const args = parseArgs(process.argv.slice(2));
  const srcPath = resolve(process.cwd(), args.src ?? resolve(repoRoot, 'work/locres/zh/Game.locres'));
  const patchesPath = resolve(process.cwd(), args.patches ?? resolve(scriptDir, 'patches.json'));
  const outPath = resolve(process.cwd(), args.out ?? resolve(scriptDir, 'Content/Localization/Game/zh/Game.locres'));
  if (!existsSync(srcPath)) throw new Error(`找不到原版 locres: ${srcPath}`);
  if (!existsSync(patchesPath)) throw new Error(`找不到补丁表: ${patchesPath}`);
  const patches = loadPatches(patchesPath);
  const srcBuf = readFileSync(srcPath);
  const srcParsed = parseLocres(srcBuf);
  const result = applyPatches(srcBuf, srcParsed, patches);
  const verify = verifyReadback(result.outBuf, srcParsed, patches);
  mkdirSync(dirname(outPath), { recursive: true });
  writeFileSync(outPath, result.outBuf);
  console.log(`[zh-fix] 源: ${srcPath}`);
  console.log(`[zh-fix] 条目 ${srcParsed.entryCount}，命名空间 ${srcParsed.namespaceCount}，字符串 ${srcParsed.strings.length} -> ${result.finalStringCount}`);
  console.log(`[zh-fix] 补丁 ${patches.size} 键，实际改动 ${verify.changed} 键，原地改写 ${result.inPlaceStrings} 条，追加 ${result.appendedStrings} 条（重指向 ${result.appendedRefs} 键）`);
  console.log(`[zh-fix] 回读自验通过，已写入 ${outPath}`);
}

try {
  main();
} catch (err) {
  console.error(`[zh-fix] 失败: ${err.message}`);
  process.exitCode = 1;
}
