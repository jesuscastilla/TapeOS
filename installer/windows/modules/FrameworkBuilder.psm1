#Requires -Version 5.1
<#
.SYNOPSIS
    Constructor Nativo del Framework TapeOS y Extractor en Flujo de Imagenes Oficiales (PS 5.1 / .NET, sin WSL ni Docker)
.DESCRIPTION
    Descarga y extrae en flujo las bases oficiales limpias (Google / cros.tech GoogleBook OS recovery.zip -> super.img,
    FydeOS / openFyde .bin.zip/.img.xz -> rootfs.img, Android-x86 / Bliss OS .iso -> system.sfs/.efs),
    construye encima la estructura completa del Framework de TapeOS (kernel 6.18.21, stage0,
    modulos, 67 perfiles de hardware, grub.cfg y tapeos.cfg) y genera directamente un pendrive
    arrancable dual MBR+UEFI o un archivo .img listo para usar.
#>

if (-not ("TapeOSNativeImageEngine" -as [type])) {
    Add-Type -ReferencedAssemblies @("System.Core", "System.IO.Compression", "System.IO.Compression.FileSystem") -TypeDefinition @"
using System;
using System.Collections.Generic;
using System.IO;
using System.IO.Compression;
using System.Runtime.InteropServices;
using System.Security.Cryptography;
using System.Text;

public static class TapeOSNativeImageEngine {
    private const int SECTOR = 512;
    private const long ALIGN = 1L << 20;
    private const int BLOCK = 4096;
    private const int RESERVED = 4096;
    private const int GEOM_SIZE = 4096;
    private const int MAX_META = 65536;
    private const int SLOTS = 2;
    private const uint GEOM_MAGIC = 0x616c4467;
    private const uint HDR_MAGIC = 0x414C5030;
    private const string SUPER_GROUP = "google_dynamic_partitions_a";
    private const int ISO_SECTOR = 2048;

    [DllImport("archiveint.dll", CallingConvention = CallingConvention.Cdecl)]
    private static extern IntPtr archive_read_new();
    [DllImport("archiveint.dll", CallingConvention = CallingConvention.Cdecl)]
    private static extern int archive_read_support_filter_all(IntPtr a);
    [DllImport("archiveint.dll", CallingConvention = CallingConvention.Cdecl)]
    private static extern int archive_read_support_format_raw(IntPtr a);
    [DllImport("archiveint.dll", CallingConvention = CallingConvention.Cdecl, CharSet = CharSet.Unicode)]
    private static extern int archive_read_open_filename_w(IntPtr a, string fn, IntPtr blockSize);
    [DllImport("archiveint.dll", CallingConvention = CallingConvention.Cdecl)]
    private static extern int archive_read_next_header(IntPtr a, out IntPtr entry);
    [DllImport("archiveint.dll", CallingConvention = CallingConvention.Cdecl)]
    private static extern IntPtr archive_read_data(IntPtr a, byte[] buf, IntPtr len);
    [DllImport("archiveint.dll", CallingConvention = CallingConvention.Cdecl)]
    private static extern int archive_read_free(IntPtr a);

    [DllImport("kernel32.dll", SetLastError = true, CharSet = CharSet.Unicode)]
    private static extern IntPtr CreateFile(string lpFileName, uint dwDesiredAccess, uint dwShareMode, IntPtr lpSecurityAttributes, uint dwCreationDisposition, uint dwFlagsAndAttributes, IntPtr hTemplateFile);
    [DllImport("kernel32.dll", SetLastError = true)]
    private static extern bool ReadFile(IntPtr hFile, [Out] byte[] lpBuffer, uint nNumberOfBytesToRead, out uint lpNumberOfBytesRead, IntPtr lpOverlapped);
    [DllImport("kernel32.dll", SetLastError = true)]
    private static extern bool WriteFile(IntPtr hFile, [In] byte[] lpBuffer, uint nNumberOfBytesToWrite, out uint lpNumberOfBytesWritten, IntPtr lpOverlapped);
    [DllImport("kernel32.dll", SetLastError = true)]
    private static extern bool SetFilePointerEx(IntPtr hFile, long liDistanceToMove, out long lpNewFilePointer, uint dwMoveMethod);
    [DllImport("kernel32.dll", SetLastError = true)]
    private static extern bool FlushFileBuffers(IntPtr hFile);
    [DllImport("kernel32.dll", SetLastError = true)]
    private static extern bool CloseHandle(IntPtr hObject);

    private sealed class ArchiveIntRawStream : Stream {
        private IntPtr _a;
        public ArchiveIntRawStream(string path) {
            _a = archive_read_new();
            if (_a == IntPtr.Zero) throw new InvalidOperationException("archive_read_new fallo.");
            archive_read_support_filter_all(_a);
            archive_read_support_format_raw(_a);
            if (archive_read_open_filename_w(_a, path, (IntPtr)262144) != 0) {
                archive_read_free(_a); _a = IntPtr.Zero;
                throw new IOException("archiveint.dll no pudo abrir: " + path);
            }
            IntPtr ent;
            if (archive_read_next_header(_a, out ent) != 0) {
                archive_read_free(_a); _a = IntPtr.Zero;
                throw new IOException("archiveint.dll no encontro flujo comprimido en: " + path);
            }
        }
        public override bool CanRead { get { return true; } }
        public override bool CanSeek { get { return false; } }
        public override bool CanWrite { get { return false; } }
        public override long Length { get { throw new NotSupportedException(); } }
        public override long Position { get { throw new NotSupportedException(); } set { throw new NotSupportedException(); } }
        public override void Flush() { }
        public override long Seek(long offset, SeekOrigin origin) { throw new NotSupportedException(); }
        public override void SetLength(long value) { throw new NotSupportedException(); }
        public override void Write(byte[] buffer, int offset, int count) { throw new NotSupportedException(); }
        public override int Read(byte[] buffer, int offset, int count) {
            if (_a == IntPtr.Zero || count <= 0) return 0;
            if (offset == 0) {
                long r = (long)archive_read_data(_a, buffer, (IntPtr)count);
                if (r < 0) throw new IOException("Error descomprimiendo flujo (.xz/.gz) con archiveint.dll.");
                return (int)r;
            }
            byte[] tmp = new byte[count];
            long r2 = (long)archive_read_data(_a, tmp, (IntPtr)count);
            if (r2 < 0) throw new IOException("Error descomprimiendo flujo (.xz/.gz) con archiveint.dll.");
            if (r2 > 0) Buffer.BlockCopy(tmp, 0, buffer, offset, (int)r2);
            return (int)r2;
        }
        protected override void Dispose(bool disposing) {
            if (_a != IntPtr.Zero) { archive_read_free(_a); _a = IntPtr.Zero; }
            base.Dispose(disposing);
        }
    }

    private sealed class ForwardReader : IDisposable {
        private Stream _stream;
        private IDisposable _owner;
        private long _pos;
        private byte[] _skipBuf = new byte[4 << 20];

        public ForwardReader(Stream stream, IDisposable owner) {
            _stream = stream;
            _owner = owner;
            _pos = 0;
        }
        public long Position { get { return _pos; } }

        public byte[] ReadExact(int count) {
            byte[] buf = new byte[count];
            int off = 0;
            while (off < count) {
                int r = _stream.Read(buf, off, count - off);
                if (r <= 0) throw new EndOfStreamException("Fin prematuro del archivo de imagen.");
                off += r;
                _pos += r;
            }
            return buf;
        }

        public int ReadChunk(byte[] buffer, int count) {
            int r = _stream.Read(buffer, 0, count);
            if (r > 0) _pos += r;
            return r;
        }

        public void SkipTo(long targetOffset) {
            if (targetOffset < _pos) throw new InvalidOperationException("No se puede retroceder en flujo comprimido (" + targetOffset + " < " + _pos + ").");
            long rem = targetOffset - _pos;
            if (rem == 0) return;
            if (_stream.CanSeek) {
                _stream.Seek(targetOffset, SeekOrigin.Begin);
                _pos = targetOffset;
                return;
            }
            while (rem > 0) {
                int ask = (int)Math.Min(rem, (long)_skipBuf.Length);
                int r = _stream.Read(_skipBuf, 0, ask);
                if (r <= 0) throw new EndOfStreamException("Fin prematuro buscando posicion " + targetOffset);
                rem -= r;
                _pos += r;
            }
        }

        public void Dispose() {
            if (_stream != null) { _stream.Dispose(); _stream = null; }
            if (_owner != null) { _owner.Dispose(); _owner = null; }
        }
    }

    private static ForwardReader OpenCompressedDiskImage(string archivePath) {
        string low = archivePath.ToLowerInvariant();
        if (low.EndsWith(".zip")) {
            ZipArchive za = ZipFile.OpenRead(archivePath);
            ZipArchiveEntry biggest = null;
            foreach (ZipArchiveEntry e in za.Entries) {
                if (biggest == null || e.Length > biggest.Length) biggest = e;
            }
            if (biggest == null) { za.Dispose(); throw new InvalidDataException("Archivo ZIP vacio: " + archivePath); }
            return new ForwardReader(biggest.Open(), za);
        }
        if (low.EndsWith(".xz") || low.EndsWith(".gz")) {
            Stream raw = new ArchiveIntRawStream(archivePath);
            return new ForwardReader(raw, null);
        }
        FileStream fs = File.OpenRead(archivePath);
        return new ForwardReader(fs, null);
    }

    private static long AlignUp(long n, long a) {
        return ((n + a - 1L) / a) * a;
    }

    private static byte[] Name36(string s) {
        byte[] src = Encoding.ASCII.GetBytes(s);
        if (src.Length >= 36) throw new ArgumentException("Nombre liblp demasiado largo: " + s);
        byte[] dst = new byte[36];
        Buffer.BlockCopy(src, 0, dst, 0, src.Length);
        return dst;
    }

    private static byte[] Sha256Bytes(byte[] data) {
        using (SHA256 sha = SHA256.Create()) {
            return sha.ComputeHash(data);
        }
    }

    private sealed class PlacedSuperPart {
        public string Name;
        public long RawSize;
        public long Offset;
        public long AlignedSize;
    }

    private static long PlanAndWriteSuperHeader(FileStream outFs, string layoutPath, List<KeyValuePair<string, long>> partSizes, out List<PlacedSuperPart> placed) {
        long metaEnd = RESERVED + (GEOM_SIZE + MAX_META * SLOTS) * 2;
        long firstLogical = AlignUp(metaEnd, ALIGN);
        long cur = firstLogical;
        placed = new List<PlacedSuperPart>();
        foreach (KeyValuePair<string, long> kv in partSizes) {
            long szAl = AlignUp(kv.Value, BLOCK);
            PlacedSuperPart pp = new PlacedSuperPart();
            pp.Name = kv.Key;
            pp.RawSize = kv.Value;
            pp.Offset = cur;
            pp.AlignedSize = szAl;
            placed.Add(pp);
            cur = AlignUp(cur + szAl, ALIGN);
        }
        long total = AlignUp(cur + ALIGN, ALIGN);

        byte[] ptab;
        using (MemoryStream ms = new MemoryStream())
        using (BinaryWriter bw = new BinaryWriter(ms)) {
            for (int i = 0; i < placed.Count; i++) {
                bw.Write(Name36(placed[i].Name));
                bw.Write((uint)1);
                bw.Write((uint)i);
                bw.Write((uint)1);
                bw.Write((uint)1);
            }
            ptab = ms.ToArray();
        }

        byte[] etab;
        using (MemoryStream ms = new MemoryStream())
        using (BinaryWriter bw = new BinaryWriter(ms)) {
            for (int i = 0; i < placed.Count; i++) {
                bw.Write((ulong)(placed[i].AlignedSize / SECTOR));
                bw.Write((uint)0);
                bw.Write((ulong)(placed[i].Offset / SECTOR));
                bw.Write((uint)0);
            }
            etab = ms.ToArray();
        }

        byte[] gtab;
        using (MemoryStream ms = new MemoryStream())
        using (BinaryWriter bw = new BinaryWriter(ms)) {
            bw.Write(Name36("default")); bw.Write((uint)0); bw.Write((ulong)0);
            bw.Write(Name36(SUPER_GROUP)); bw.Write((uint)0); bw.Write((ulong)0);
            gtab = ms.ToArray();
        }

        byte[] btab;
        using (MemoryStream ms = new MemoryStream())
        using (BinaryWriter bw = new BinaryWriter(ms)) {
            bw.Write((ulong)(firstLogical / SECTOR));
            bw.Write((uint)ALIGN);
            bw.Write((uint)0);
            bw.Write((ulong)total);
            bw.Write(Name36("super"));
            bw.Write((uint)0);
            btab = ms.ToArray();
        }

        byte[] tables = new byte[ptab.Length + etab.Length + gtab.Length + btab.Length];
        int toff = 0;
        Buffer.BlockCopy(ptab, 0, tables, toff, ptab.Length); toff += ptab.Length;
        Buffer.BlockCopy(etab, 0, tables, toff, etab.Length); toff += etab.Length;
        Buffer.BlockCopy(gtab, 0, tables, toff, gtab.Length); toff += gtab.Length;
        Buffer.BlockCopy(btab, 0, tables, toff, btab.Length);

        byte[] tablesSha = Sha256Bytes(tables);
        uint[] descs = new uint[12];
        uint doff = 0;
        int[][] specs = new int[][] {
            new int[] { ptab.Length, 52 },
            new int[] { etab.Length, 24 },
            new int[] { gtab.Length, 48 },
            new int[] { btab.Length, 64 }
        };
        for (int s = 0; s < 4; s++) {
            descs[s * 3] = doff;
            descs[s * 3 + 1] = (uint)(specs[s][0] / specs[s][1]);
            descs[s * 3 + 2] = (uint)specs[s][1];
            doff += (uint)specs[s][0];
        }

        byte[] hdrZero = BuildLpHeader(new byte[32], (uint)tables.Length, tablesSha, descs);
        byte[] hdr = BuildLpHeader(Sha256Bytes(hdrZero), (uint)tables.Length, tablesSha, descs);
        byte[] meta = new byte[hdr.Length + tables.Length];
        Buffer.BlockCopy(hdr, 0, meta, 0, hdr.Length);
        Buffer.BlockCopy(tables, 0, meta, hdr.Length, tables.Length);

        byte[] geomZero = BuildLpGeometry(new byte[32]);
        byte[] geom = BuildLpGeometry(Sha256Bytes(geomZero));

        outFs.SetLength(total);
        outFs.Seek(RESERVED, SeekOrigin.Begin); outFs.Write(geom, 0, geom.Length);
        outFs.Seek(RESERVED + GEOM_SIZE, SeekOrigin.Begin); outFs.Write(geom, 0, geom.Length);
        long mbase = RESERVED + GEOM_SIZE * 2;
        for (int slot = 0; slot < SLOTS * 2; slot++) {
            outFs.Seek(mbase + slot * MAX_META, SeekOrigin.Begin);
            outFs.Write(meta, 0, meta.Length);
        }

        StringBuilder sb = new StringBuilder();
        for (int i = 0; i < placed.Count; i++) {
            sb.AppendFormat("{0} {1} {2}\n", placed[i].Name, placed[i].Offset / SECTOR, placed[i].AlignedSize / SECTOR);
        }
        File.WriteAllText(layoutPath, sb.ToString(), new UTF8Encoding(false));
        return total;
    }

    private static byte[] BuildLpHeader(byte[] hdrChecksum, uint tablesLen, byte[] tablesSha, uint[] descs) {
        using (MemoryStream ms = new MemoryStream(128))
        using (BinaryWriter bw = new BinaryWriter(ms)) {
            bw.Write(HDR_MAGIC);
            bw.Write((ushort)10);
            bw.Write((ushort)0);
            bw.Write((uint)128);
            bw.Write(hdrChecksum);
            bw.Write(tablesLen);
            bw.Write(tablesSha);
            for (int i = 0; i < 12; i++) bw.Write(descs[i]);
            return ms.ToArray();
        }
    }

    private static byte[] BuildLpGeometry(byte[] checksum) {
        using (MemoryStream ms = new MemoryStream(52))
        using (BinaryWriter bw = new BinaryWriter(ms)) {
            bw.Write(GEOM_MAGIC);
            bw.Write((uint)52);
            bw.Write(checksum);
            bw.Write((uint)MAX_META);
            bw.Write((uint)SLOTS);
            bw.Write((uint)BLOCK);
            return ms.ToArray();
        }
    }

    public static void BuildSuperFromParts(string partsDir, string outSuperImg, string outSuperLayout, Action<int, long, long> progress) {
        string[] names = new string[] { "system_a", "vendor_a", "product_a", "system_ext_a", "system_dlkm_a", "vendor_dlkm_a" };
        List<KeyValuePair<string, long>> sizes = new List<KeyValuePair<string, long>>();
        long sumBytes = 0;
        for (int i = 0; i < names.Length; i++) {
            string p = Path.Combine(partsDir, names[i] + ".img");
            if (!File.Exists(p)) throw new FileNotFoundException("Falta particion base: " + p);
            long len = new FileInfo(p).Length;
            sizes.Add(new KeyValuePair<string, long>(names[i], len));
            sumBytes += len;
        }
        Directory.CreateDirectory(Path.GetDirectoryName(Path.GetFullPath(outSuperImg)));
        List<PlacedSuperPart> placed;
        using (FileStream outFs = new FileStream(outSuperImg, FileMode.Create, FileAccess.ReadWrite, FileShare.None)) {
            PlanAndWriteSuperHeader(outFs, outSuperLayout, sizes, out placed);
            byte[] buf = new byte[4 << 20];
            long done = 0;
            for (int i = 0; i < placed.Count; i++) {
                outFs.Seek(placed[i].Offset, SeekOrigin.Begin);
                string srcPath = Path.Combine(partsDir, placed[i].Name + ".img");
                using (FileStream src = File.OpenRead(srcPath)) {
                    int r;
                    while ((r = src.Read(buf, 0, buf.Length)) > 0) {
                        outFs.Write(buf, 0, r);
                        done += r;
                        if (progress != null && sumBytes > 0) {
                            progress((int)((done * 100L) / sumBytes), done, sumBytes);
                        }
                    }
                }
            }
        }
    }

    private sealed class CopyJob : IComparable<CopyJob> {
        public long SrcOffset;
        public long Length;
        public long DstOffset;
        public int CompareTo(CopyJob other) { return SrcOffset.CompareTo(other.SrcOffset); }
    }

    public static void ExtractGoogleSuperFromArchive(string archivePath, string outSuperImg, string outSuperLayout, Action<int, long, long> progress) {
        string[] wanted = new string[] { "system_a", "vendor_a", "product_a", "system_ext_a", "system_dlkm_a", "vendor_dlkm_a" };
        using (ForwardReader fr = OpenCompressedDiskImage(archivePath)) {
            fr.SkipTo(SECTOR);
            byte[] gptHdr = fr.ReadExact(SECTOR);
            if (Encoding.ASCII.GetString(gptHdr, 0, 8) != "EFI PART") {
                throw new InvalidDataException("No se encontro cabecera GPT en " + archivePath);
            }
            ulong entriesLba = BitConverter.ToUInt64(gptHdr, 72);
            uint partCount = BitConverter.ToUInt32(gptHdr, 80);
            uint entrySize = BitConverter.ToUInt32(gptHdr, 84);
            fr.SkipTo((long)entriesLba * SECTOR);
            byte[] gptTable = fr.ReadExact((int)(partCount * entrySize));

            long superBase = -1;
            for (uint i = 0; i < partCount; i++) {
                int off = (int)(i * entrySize);
                bool allZero = true;
                for (int k = 0; k < 16; k++) { if (gptTable[off + k] != 0) { allZero = false; break; } }
                if (allZero) continue;
                ulong firstLba = BitConverter.ToUInt64(gptTable, off + 32);
                string pname = Encoding.Unicode.GetString(gptTable, off + 56, 72).TrimEnd('\0');
                if (pname == "super" || pname == "super_a") {
                    superBase = (long)firstLba * SECTOR;
                    break;
                }
            }
            if (superBase < 0) throw new InvalidDataException("No existe particion 'super' en " + archivePath);

            fr.SkipTo(superBase + 4096);
            byte[] geo = fr.ReadExact(4096);
            uint gMagic = BitConverter.ToUInt32(geo, 0);
            if (gMagic != GEOM_MAGIC) throw new InvalidDataException("Geometria liblp invalida en super.");
            uint metaMax = BitConverter.ToUInt32(geo, 40);

            fr.SkipTo(superBase + 4096 + 8192);
            byte[] head = fr.ReadExact((int)metaMax);
            uint hMagic = BitConverter.ToUInt32(head, 0);
            if (hMagic != HDR_MAGIC) throw new InvalidDataException("Metadatos liblp invalidos en super.");
            uint hsize = BitConverter.ToUInt32(head, 8);
            uint pOff = BitConverter.ToUInt32(head, 80);
            uint pN   = BitConverter.ToUInt32(head, 84);
            uint pSz  = BitConverter.ToUInt32(head, 88);
            uint eOff = BitConverter.ToUInt32(head, 92);
            uint eN   = BitConverter.ToUInt32(head, 96);
            uint eSz  = BitConverter.ToUInt32(head, 100);

            long[] extNumSec = new long[eN];
            uint[] extType   = new uint[eN];
            long[] extData   = new long[eN];
            for (uint i = 0; i < eN; i++) {
                int eo = (int)(hsize + eOff + i * eSz);
                extNumSec[i] = (long)BitConverter.ToUInt64(head, eo);
                extType[i]   = BitConverter.ToUInt32(head, eo + 8);
                extData[i]   = (long)BitConverter.ToUInt64(head, eo + 12);
            }

            Dictionary<string, List<KeyValuePair<long, long>>> lpMap = new Dictionary<string, List<KeyValuePair<long, long>>>();
            for (uint i = 0; i < pN; i++) {
                int po = (int)(hsize + pOff + i * pSz);
                int nlen = 0;
                while (nlen < 36 && head[po + nlen] != 0) nlen++;
                string lpName = Encoding.ASCII.GetString(head, po, nlen);
                uint firstExt = BitConverter.ToUInt32(head, po + 40);
                uint numExt   = BitConverter.ToUInt32(head, po + 44);
                List<KeyValuePair<long, long>> ranges = new List<KeyValuePair<long, long>>();
                for (uint j = 0; j < numExt; j++) {
                    uint ei = firstExt + j;
                    long srcByte = (extType[ei] == 0) ? (superBase + extData[ei] * SECTOR) : -1L;
                    ranges.Add(new KeyValuePair<long, long>(srcByte, extNumSec[ei] * SECTOR));
                }
                lpMap[lpName] = ranges;
            }

            List<KeyValuePair<string, long>> partSizes = new List<KeyValuePair<string, long>>();
            for (int i = 0; i < wanted.Length; i++) {
                if (!lpMap.ContainsKey(wanted[i])) throw new InvalidDataException("Falta particion logica '" + wanted[i] + "' en recovery.");
                long totLen = 0;
                foreach (KeyValuePair<long, long> rg in lpMap[wanted[i]]) totLen += rg.Value;
                partSizes.Add(new KeyValuePair<string, long>(wanted[i], totLen));
            }

            Directory.CreateDirectory(Path.GetDirectoryName(Path.GetFullPath(outSuperImg)));
            List<PlacedSuperPart> placed;
            using (FileStream outFs = new FileStream(outSuperImg, FileMode.Create, FileAccess.ReadWrite, FileShare.None)) {
                PlanAndWriteSuperHeader(outFs, outSuperLayout, partSizes, out placed);
                Dictionary<string, long> baseOffsets = new Dictionary<string, long>();
                for (int i = 0; i < placed.Count; i++) baseOffsets[placed[i].Name] = placed[i].Offset;

                List<CopyJob> jobs = new List<CopyJob>();
                long totalCopy = 0;
                for (int i = 0; i < wanted.Length; i++) {
                    long curInPart = 0;
                    long dstPartStart = baseOffsets[wanted[i]];
                    foreach (KeyValuePair<long, long> rg in lpMap[wanted[i]]) {
                        if (rg.Key >= 0 && rg.Value > 0) {
                            CopyJob cj = new CopyJob();
                            cj.SrcOffset = rg.Key;
                            cj.Length = rg.Value;
                            cj.DstOffset = dstPartStart + curInPart;
                            jobs.Add(cj);
                            totalCopy += rg.Value;
                        }
                        curInPart += rg.Value;
                    }
                }
                jobs.Sort();

                byte[] buf = new byte[4 << 20];
                long done = 0;
                long lastPct = -1;
                for (int i = 0; i < jobs.Count; i++) {
                    CopyJob j = jobs[i];
                    fr.SkipTo(j.SrcOffset);
                    outFs.Seek(j.DstOffset, SeekOrigin.Begin);
                    long rem = j.Length;
                    while (rem > 0) {
                        int ask = (int)Math.Min(rem, (long)buf.Length);
                        int r = fr.ReadChunk(buf, ask);
                        if (r <= 0) throw new EndOfStreamException("El flujo termino dentro de una particion super.");
                        outFs.Write(buf, 0, r);
                        rem -= r;
                        done += r;
                        if (progress != null && totalCopy > 0) {
                            long pct = (done * 100L) / totalCopy;
                            if (pct != lastPct) { lastPct = pct; progress((int)pct, done, totalCopy); }
                        }
                    }
                }
            }
        }
    }

    public static void ExtractGptRootfsFromArchive(string archivePath, string outRootfsImg, Action<int, long, long> progress) {
        using (ForwardReader fr = OpenCompressedDiskImage(archivePath)) {
            fr.SkipTo(SECTOR);
            byte[] gptHdr = fr.ReadExact(SECTOR);
            if (Encoding.ASCII.GetString(gptHdr, 0, 8) != "EFI PART") {
                throw new InvalidDataException("No se encontro cabecera GPT en " + archivePath);
            }
            ulong entriesLba = BitConverter.ToUInt64(gptHdr, 72);
            uint partCount = BitConverter.ToUInt32(gptHdr, 80);
            uint entrySize = BitConverter.ToUInt32(gptHdr, 84);
            fr.SkipTo((long)entriesLba * SECTOR);
            byte[] gptTable = fr.ReadExact((int)(partCount * entrySize));

            long rootStart = -1;
            long rootLen = -1;
            long p3Start = -1;
            long p3Len = -1;
            for (uint i = 0; i < partCount; i++) {
                int off = (int)(i * entrySize);
                bool allZero = true;
                for (int k = 0; k < 16; k++) { if (gptTable[off + k] != 0) { allZero = false; break; } }
                if (allZero) continue;
                ulong firstLba = BitConverter.ToUInt64(gptTable, off + 32);
                ulong lastLba  = BitConverter.ToUInt64(gptTable, off + 40);
                string pname = Encoding.Unicode.GetString(gptTable, off + 56, 72).TrimEnd('\0');
                long st = (long)firstLba * SECTOR;
                long ln = (long)(lastLba - firstLba + 1UL) * SECTOR;
                if (i == 2) { p3Start = st; p3Len = ln; }
                if (pname == "ROOT-A" || pname == "ROOT") { rootStart = st; rootLen = ln; break; }
            }
            if (rootStart < 0) { rootStart = p3Start; rootLen = p3Len; }
            if (rootStart < 0 || rootLen <= 4096) {
                throw new InvalidDataException("No se encontro la particion ROOT-A en " + archivePath);
            }

            fr.SkipTo(rootStart);
            byte[] head4k = fr.ReadExact(4096);
            long copyTotal = rootLen;
            ushort extMagic = BitConverter.ToUInt16(head4k, 1024 + 56);
            if (extMagic == 0xEF53) {
                ulong blocksLo = BitConverter.ToUInt32(head4k, 1024 + 4);
                uint logBlock  = BitConverter.ToUInt32(head4k, 1024 + 24);
                uint incompat  = BitConverter.ToUInt32(head4k, 1024 + 96);
                ulong blocks = blocksLo;
                if ((incompat & 0x80U) != 0) {
                    ulong blocksHi = BitConverter.ToUInt32(head4k, 1024 + 336);
                    blocks |= (blocksHi << 32);
                }
                if (logBlock <= 6 && blocks > 0) {
                    long blockSize = 1024L << (int)logBlock;
                    long fsBytes = (long)blocks * blockSize;
                    if (fsBytes >= 64L * 1024L * 1024L && fsBytes < rootLen) {
                        copyTotal = AlignUp(fsBytes, 4096);
                    }
                }
            }

            Directory.CreateDirectory(Path.GetDirectoryName(Path.GetFullPath(outRootfsImg)));
            using (FileStream outFs = new FileStream(outRootfsImg, FileMode.Create, FileAccess.Write, FileShare.None)) {
                outFs.Write(head4k, 0, head4k.Length);
                long rem = copyTotal - head4k.Length;
                long done = head4k.Length;
                long lastPct = -1;
                byte[] buf = new byte[4 << 20];
                while (rem > 0) {
                    int ask = (int)Math.Min(rem, (long)buf.Length);
                    int r = fr.ReadChunk(buf, ask);
                    if (r <= 0) throw new EndOfStreamException("Fin prematuro extrayendo ROOT-A.");
                    outFs.Write(buf, 0, r);
                    rem -= r;
                    done += r;
                    if (progress != null && copyTotal > 0) {
                        long pct = (done * 100L) / copyTotal;
                        if (pct != lastPct) { lastPct = pct; progress((int)pct, done, copyTotal); }
                    }
                }
            }
        }
    }

    private sealed class IsoRec {
        public string Name;
        public byte Flags;
        public uint Extent;
        public uint Size;
    }

    private static List<IsoRec> ReadIsoDir(FileStream f, uint extent, uint size) {
        List<IsoRec> list = new List<IsoRec>();
        uint pos = 0;
        byte[] block = new byte[ISO_SECTOR];
        while (pos < size) {
            f.Seek((long)extent * ISO_SECTOR + pos, SeekOrigin.Begin);
            int toRead = (int)Math.Min((uint)ISO_SECTOR, size - pos);
            int got = f.Read(block, 0, toRead);
            if (got <= 0) break;
            int off = 0;
            while (off < got) {
                int len = block[off];
                if (len == 0 || off + len > got || len < 34) break;
                byte flags = block[off + 25];
                uint ext = BitConverter.ToUInt32(block, off + 2);
                uint sz  = BitConverter.ToUInt32(block, off + 10);
                int nl   = block[off + 32];
                if (nl > 0 && off + 33 + nl <= off + len) {
                    if (!(nl == 1 && (block[off + 33] == 0 || block[off + 33] == 1))) {
                        string nm = Encoding.ASCII.GetString(block, off + 33, nl);
                        if (nm.EndsWith(";1") || nm.EndsWith(";0")) nm = nm.Substring(0, nm.Length - 2);
                        if (nm.EndsWith(".")) nm = nm.Substring(0, nm.Length - 1);
                        IsoRec r = new IsoRec();
                        r.Name = nm; r.Flags = flags; r.Extent = ext; r.Size = sz;
                        list.Add(r);
                    }
                }
                off += len;
            }
            pos += (uint)ISO_SECTOR;
        }
        return list;
    }

    private static List<KeyValuePair<uint, uint>> FindIsoFile(FileStream f, uint dirExt, uint dirSz, string targetLow, int depth) {
        List<IsoRec> recs = ReadIsoDir(f, dirExt, dirSz);
        for (int i = 0; i < recs.Count; i++) {
            if (recs[i].Name.ToLowerInvariant() == targetLow && (recs[i].Flags & 0x02) == 0) {
                List<KeyValuePair<uint, uint>> extents = new List<KeyValuePair<uint, uint>>();
                for (int j = i; j < recs.Count; j++) {
                    if (recs[j].Name.ToLowerInvariant() != targetLow) continue;
                    extents.Add(new KeyValuePair<uint, uint>(recs[j].Extent, recs[j].Size));
                    if ((recs[j].Flags & 0x80) == 0) break;
                }
                return extents;
            }
        }
        if (depth > 0) {
            for (int i = 0; i < recs.Count; i++) {
                if ((recs[i].Flags & 0x02) != 0) {
                    List<KeyValuePair<uint, uint>> sub = FindIsoFile(f, recs[i].Extent, recs[i].Size, targetLow, depth - 1);
                    if (sub != null) return sub;
                }
            }
        }
        return null;
    }

    public static string ExtractIsoAospPayloads(string isoPath, string outDir, Action<int, long, long> progress) {
        Directory.CreateDirectory(outDir);
        using (FileStream f = File.OpenRead(isoPath)) {
            uint rootExt = 0;
            uint rootSz = 0;
            bool foundPvd = false;
            byte[] sec = new byte[ISO_SECTOR];
            for (int s = 16; s < 64; s++) {
                f.Seek((long)s * ISO_SECTOR, SeekOrigin.Begin);
                if (f.Read(sec, 0, ISO_SECTOR) < ISO_SECTOR) break;
                if (sec[0] == 1 && Encoding.ASCII.GetString(sec, 1, 5) == "CD001") {
                    rootExt = BitConverter.ToUInt32(sec, 156 + 2);
                    rootSz  = BitConverter.ToUInt32(sec, 156 + 10);
                    foundPvd = true;
                    break;
                }
                if (sec[0] == 255) break;
            }
            if (!foundPvd) throw new InvalidDataException("El archivo no es una imagen ISO9660 valida: " + isoPath);

            string[] mainTargets = new string[] { "system.efs", "system.sfs", "system.img" };
            string mainFound = null;
            List<KeyValuePair<uint, uint>> mainExtents = null;
            for (int i = 0; i < mainTargets.Length; i++) {
                mainExtents = FindIsoFile(f, rootExt, rootSz, mainTargets[i], 3);
                if (mainExtents != null) { mainFound = mainTargets[i]; break; }
            }
            if (mainFound == null) throw new InvalidDataException("No se encontro system.efs, system.sfs ni system.img dentro de " + isoPath);

            long totalBytes = 0;
            foreach (KeyValuePair<uint, uint> ex in mainExtents) totalBytes += ex.Value;
            List<KeyValuePair<uint, uint>> ramExt = FindIsoFile(f, rootExt, rootSz, "ramdisk.img", 3);
            if (ramExt != null) foreach (KeyValuePair<uint, uint> ex in ramExt) totalBytes += ex.Value;

            byte[] buf = new byte[1 << 20];
            long done = 0;
            WriteIsoExtents(f, mainExtents, Path.Combine(outDir, mainFound), buf, ref done, totalBytes, progress);
            if (ramExt != null) {
                WriteIsoExtents(f, ramExt, Path.Combine(outDir, "ramdisk.img"), buf, ref done, totalBytes, progress);
            }
            return mainFound;
        }
    }

    private static void WriteIsoExtents(FileStream f, List<KeyValuePair<uint, uint>> extents, string dstPath, byte[] buf, ref long done, long total, Action<int, long, long> progress) {
        long lastPct = -1;
        using (FileStream outFs = new FileStream(dstPath, FileMode.Create, FileAccess.Write, FileShare.None)) {
            for (int i = 0; i < extents.Count; i++) {
                f.Seek((long)extents[i].Key * ISO_SECTOR, SeekOrigin.Begin);
                long rem = extents[i].Value;
                while (rem > 0) {
                    int ask = (int)Math.Min(rem, (long)buf.Length);
                    int r = f.Read(buf, 0, ask);
                    if (r <= 0) break;
                    outFs.Write(buf, 0, r);
                    rem -= r;
                    done += r;
                    if (progress != null && total > 0) {
                        long pct = (done * 100L) / total;
                        if (pct != lastPct) { lastPct = pct; progress((int)pct, done, total); }
                    }
                }
            }
        }
    }

    public static void WriteMbrBootSectors(string targetDeviceOrFile, string mbrBootBinPath, string coreGapBinPath) {
        byte[] mbrBoot = File.ReadAllBytes(mbrBootBinPath);
        if (mbrBoot.Length < 440) throw new InvalidDataException("mbr_boot.bin invalido (< 440 bytes).");
        byte[] coreGap = File.Exists(coreGapBinPath) ? File.ReadAllBytes(coreGapBinPath) : new byte[0];
        int totalNeeded = AlignUpInt(512 + coreGap.Length, 4096);
        if (totalNeeded > 2048 * 512) throw new InvalidDataException("core_gap.bin excede el hueco previo a LBA 2048.");

        if (targetDeviceOrFile.StartsWith(@"\\.\")) {
            IntPtr h = CreateFile(targetDeviceOrFile, 0xC0000000U, 3U, IntPtr.Zero, 3U, 0U, IntPtr.Zero);
            if (h == IntPtr.Zero || h == new IntPtr(-1)) {
                throw new IOException("No se pudo abrir " + targetDeviceOrFile + " para inyectar MBR (Win32 " + Marshal.GetLastWin32Error() + ").");
            }
            try {
                byte[] secBuf = new byte[totalNeeded];
                long newPos;
                SetFilePointerEx(h, 0, out newPos, 0);
                uint got;
                if (!ReadFile(h, secBuf, 4096U, out got, IntPtr.Zero) || got < 512U) {
                    throw new IOException("No se pudo leer LBA 0 de " + targetDeviceOrFile + " (Win32 " + Marshal.GetLastWin32Error() + ").");
                }
                Buffer.BlockCopy(mbrBoot, 0, secBuf, 0, 440);
                secBuf[510] = 0x55; secBuf[511] = 0xAA;
                if (coreGap.Length > 0) {
                    Array.Clear(secBuf, 512, totalNeeded - 512);
                    Buffer.BlockCopy(coreGap, 0, secBuf, 512, coreGap.Length);
                }
                SetFilePointerEx(h, 0, out newPos, 0);
                uint written;
                if (!WriteFile(h, secBuf, (uint)totalNeeded, out written, IntPtr.Zero) || written != (uint)totalNeeded) {
                    throw new IOException("No se pudo escribir codigo de arranque MBR en " + targetDeviceOrFile + " (Win32 " + Marshal.GetLastWin32Error() + ").");
                }
                FlushFileBuffers(h);
            } finally {
                CloseHandle(h);
            }
        } else {
            using (FileStream fs = new FileStream(targetDeviceOrFile, FileMode.Open, FileAccess.ReadWrite, FileShare.None)) {
                byte[] sec0 = new byte[512];
                fs.Seek(0, SeekOrigin.Begin);
                if (fs.Read(sec0, 0, 512) < 512) throw new IOException("Imagen demasiado corta para MBR.");
                Buffer.BlockCopy(mbrBoot, 0, sec0, 0, 440);
                sec0[510] = 0x55; sec0[511] = 0xAA;
                fs.Seek(0, SeekOrigin.Begin);
                fs.Write(sec0, 0, 512);
                if (coreGap.Length > 0) {
                    fs.Seek(512, SeekOrigin.Begin);
                    fs.Write(coreGap, 0, coreGap.Length);
                }
                fs.Flush();
            }
        }
    }

    private static int AlignUpInt(int n, int a) {
        return ((n + a - 1) / a) * a;
    }
}
"@
}

function Get-TapeOSFrameworkBaseUrl {
    param([string]$RepoRoot = "")
    $candidates = New-Object System.Collections.Generic.List[string]
    if ($RepoRoot) { $candidates.Add((Join-Path $RepoRoot "tapeos-config.json")) }
    if ($PSScriptRoot) {
        try { $candidates.Add([System.IO.Path]::GetFullPath((Join-Path $PSScriptRoot "..\..\..\tapeos-config.json"))) } catch { }
    }
    $appBase = [System.AppDomain]::CurrentDomain.BaseDirectory.TrimEnd('\')
    if ($appBase) { $candidates.Add((Join-Path $appBase "tapeos-config.json")) }
    if ($Global:TapeOSEmbeddedAssetsDir) { $candidates.Add((Join-Path $Global:TapeOSEmbeddedAssetsDir "tapeos-config.json")) }
    $candidates.Add("C:\TapeOS\tapeos-config.json")

    foreach ($c in $candidates) {
        if ($c -and (Test-Path -LiteralPath $c)) {
            try {
                $raw = [System.IO.File]::ReadAllText($c, [System.Text.Encoding]::UTF8).TrimStart([char]0xFEFF)
                $cfg = $raw | ConvertFrom-Json
                if ($cfg.PSObject.Properties["frameworkBaseUrl"] -and $cfg.frameworkBaseUrl) {
                    return ($cfg.frameworkBaseUrl.TrimEnd('/') + '/')
                }
            } catch { }
        }
    }
    return "https://github.com/jesuscastilla/TapeOS/releases/download/latest-build/"
}

function Expand-TapeOSZipOverwrite {
    param(
        [Parameter(Mandatory = $true)][string]$ZipPath,
        [Parameter(Mandatory = $true)][string]$DestinationDir
    )
    Add-Type -AssemblyName System.IO.Compression
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    New-Item -ItemType Directory -Path $DestinationDir -Force | Out-Null
    $destFull = [System.IO.Path]::GetFullPath($DestinationDir).TrimEnd('\') + "\"
    $za = [System.IO.Compression.ZipFile]::OpenRead($ZipPath)
    try {
        foreach ($entry in $za.Entries) {
            $rel = $entry.FullName.Replace('/', '\').TrimStart('\')
            if (-not $rel) { continue }
            $targetPath = [System.IO.Path]::GetFullPath((Join-Path $DestinationDir $rel))
            if (-not $targetPath.StartsWith($destFull, [System.StringComparison]::OrdinalIgnoreCase)) {
                throw "Ruta insegura dentro de archivo ZIP: $($entry.FullName)"
            }
            if ([string]::IsNullOrEmpty($entry.Name)) {
                New-Item -ItemType Directory -Path $targetPath -Force | Out-Null
                continue
            }
            $parentDir = Split-Path -Parent $targetPath
            if ($parentDir -and -not (Test-Path -LiteralPath $parentDir)) {
                New-Item -ItemType Directory -Path $parentDir -Force | Out-Null
            }
            [System.IO.Compression.ZipFileExtensions]::ExtractToFile($entry, $targetPath, $true)
        }
    } finally {
        $za.Dispose()
    }
}

function Resolve-TapeOSReleaseAssetFallbackUrl {
    param([Parameter(Mandatory = $true)][string]$AssetName)
    try {
        [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
        $req = [System.Net.HttpWebRequest]::Create("https://api.github.com/repos/jesuscastilla/TapeOS/releases?per_page=10")
        $req.UserAgent = "TapeOS-Installer/2.0"
        $req.Timeout = 12000
        $resp = $req.GetResponse()
        try {
            $sr = New-Object System.IO.StreamReader($resp.GetResponseStream(), [System.Text.Encoding]::UTF8)
            $raw = $sr.ReadToEnd()
            $sr.Close()
            $pattern = '"browser_download_url"\s*:\s*"(https://github\.com/[^"]+/' + [regex]::Escape($AssetName) + ')"'
            $m = [regex]::Match($raw, $pattern)
            if ($m.Success) { return $m.Groups[1].Value }
        } finally {
            $resp.Close()
        }
    } catch { }
    return ""
}

function Resolve-TapeOSFrameworkTree {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][ValidateSet("free", "full", "igpu", "dgpu")][string]$Edition,
        [string]$RepoRoot = "",
        [string]$CacheRoot = "C:\TapeOS\framework",
        [scriptblock]$ProgressCallback = $null
    )
    if ($Edition -in @("igpu", "dgpu")) { $Edition = "full" }

    $roots = New-Object System.Collections.Generic.List[string]
    $seedDirs = New-Object System.Collections.Generic.List[string]
    if ($RepoRoot) { $seedDirs.Add($RepoRoot) }
    if ($PSScriptRoot) { $seedDirs.Add($PSScriptRoot) }
    $appBase = [System.AppDomain]::CurrentDomain.BaseDirectory.TrimEnd('\')
    if ($appBase) { $seedDirs.Add($appBase) }
    try { $seedDirs.Add((Get-Location).Path) } catch { }

    # Recorrer directorios padre (0..4 niveles) para localizar framework\ tanto desde installer\windows como desde dist\*.exe
    foreach ($sd in $seedDirs) {
        if (-not $sd) { continue }
        $cur = $sd
        for ($depth = 0; $depth -le 4 -and $cur; $depth++) {
            $candFw = Join-Path $cur "framework"
            if (-not $roots.Contains($candFw)) { $roots.Add($candFw) }
            $parent = Split-Path -Parent $cur
            if (-not $parent -or $parent -eq $cur) { break }
            $cur = $parent
        }
    }
    if (-not $roots.Contains($CacheRoot)) { $roots.Add($CacheRoot) }

    # Primero buscar en arboles locales de desarrollo (excluyendo la cache descargada para poder validar su version)
    foreach ($r in $roots) {
        if (-not $r -or $r -eq $CacheRoot -or -not (Test-Path -LiteralPath $r)) { continue }
        $edDir = Join-Path $r "editions\$Edition"
        $rtDir = Join-Path $r "runtime"
        $prDir = Join-Path $r "profiles"
        if ((Test-Path -LiteralPath (Join-Path $edDir "BOOTX64.EFI")) -and
            (Test-Path -LiteralPath (Join-Path $edDir "modules")) -and
            (Test-Path -LiteralPath (Join-Path $rtDir "stage0_init.sh")) -and
            (Test-Path -LiteralPath $prDir)) {
            return [PSCustomObject]@{
                FrameworkRoot = $r
                EditionDir    = $edDir
                RuntimeDir    = $rtDir
                ProfilesDir   = $prDir
            }
        }
    }

    # Si no esta en el repositorio local (ej. EXE ejecutado en otro PC), verificar/actualizar la cache desde Releases
    $fwUrlBase = Get-TapeOSFrameworkBaseUrl -RepoRoot $RepoRoot
    New-Item -ItemType Directory -Path $CacheRoot -Force | Out-Null

    $remoteHashes = @{}
    try {
        $manRaw = Invoke-TapeOSHttpGetText -Url ($fwUrlBase + "framework-manifest.json") -TimeoutMs 8000
        $manObj = $manRaw | ConvertFrom-Json
        foreach ($p in @($manObj.packages)) {
            if ($p.name -and $p.sha256) { $remoteHashes[[string]$p.name] = ([string]$p.sha256).ToLower() }
        }
    } catch { }

    $stateFile = Join-Path $CacheRoot ".installed-packages.json"
    $localHashes = @{}
    if (Test-Path -LiteralPath $stateFile) {
        try {
            $stObj = ([System.IO.File]::ReadAllText($stateFile, [System.Text.Encoding]::UTF8).TrimStart([char]0xFEFF)) | ConvertFrom-Json
            foreach ($prop in $stObj.PSObject.Properties) { $localHashes[$prop.Name] = ([string]$prop.Value).ToLower() }
        } catch { }
    }

    $edCacheDir = Join-Path $CacheRoot "editions\$Edition"
    $edAsset = "TapeOS-Framework-$Edition.zip"
    $needEd = (-not (Test-Path -LiteralPath (Join-Path $edCacheDir "BOOTX64.EFI"))) -or
              ($remoteHashes.ContainsKey($edAsset) -and ($localHashes[$edAsset] -ne $remoteHashes[$edAsset]))
    if ($needEd) {
        $edZip  = Join-Path $CacheRoot $edAsset
        $edFall = Resolve-TapeOSReleaseAssetFallbackUrl -AssetName $edAsset
        $edSha  = if ($remoteHashes.ContainsKey($edAsset)) { $remoteHashes[$edAsset] } else { "" }
        try {
            Start-TapeOSDownload -Url ($fwUrlBase + $edAsset) -FallbackUrl $edFall -ExpectedSha256 $edSha -DestinationFile $edZip -ProgressCallback $ProgressCallback | Out-Null
            $actualEdSha = (Get-FileHash -LiteralPath $edZip -Algorithm SHA256).Hash.ToLower()
            Expand-TapeOSZipOverwrite -ZipPath $edZip -DestinationDir $CacheRoot
            $localHashes[$edAsset] = $actualEdSha
        } catch {
            Remove-Item -LiteralPath $edZip -Force -ErrorAction SilentlyContinue
            if (-not (Test-Path -LiteralPath (Join-Path $edCacheDir "BOOTX64.EFI"))) {
                throw "No se pudo obtener el paquete del Framework '$edAsset' desde GitHub Releases ($($fwUrlBase + $edAsset)).`nPublica los paquetes con '.\tools\pack-framework.ps1 -Upload' o ejecuta el instalador dentro de la carpeta del proyecto.`nDetalle: $($_.Exception.Message)"
            }
        } finally {
            Remove-Item -LiteralPath $edZip -Force -ErrorAction SilentlyContinue
        }
    }

    $rtCacheDir = Join-Path $CacheRoot "runtime"
    $rtAsset = "TapeOS-Runtime.zip"
    $needRt = (-not (Test-Path -LiteralPath (Join-Path $rtCacheDir "stage0_init.sh"))) -or
              (-not (Test-Path -LiteralPath (Join-Path $rtCacheDir "efi\grubx64.efi"))) -or
              ($remoteHashes.ContainsKey($rtAsset) -and ($localHashes[$rtAsset] -ne $remoteHashes[$rtAsset]))
    if ($needRt) {
        $rtZip  = Join-Path $CacheRoot $rtAsset
        $rtFall = Resolve-TapeOSReleaseAssetFallbackUrl -AssetName $rtAsset
        $rtSha  = if ($remoteHashes.ContainsKey($rtAsset)) { $remoteHashes[$rtAsset] } else { "" }
        try {
            Start-TapeOSDownload -Url ($fwUrlBase + $rtAsset) -FallbackUrl $rtFall -ExpectedSha256 $rtSha -DestinationFile $rtZip -ProgressCallback $ProgressCallback | Out-Null
            $actualRtSha = (Get-FileHash -LiteralPath $rtZip -Algorithm SHA256).Hash.ToLower()
            Expand-TapeOSZipOverwrite -ZipPath $rtZip -DestinationDir $CacheRoot
            $localHashes[$rtAsset] = $actualRtSha
        } catch {
            Remove-Item -LiteralPath $rtZip -Force -ErrorAction SilentlyContinue
            if (-not (Test-Path -LiteralPath (Join-Path $rtCacheDir "stage0_init.sh"))) {
                throw "No se pudo obtener el paquete de runtime '$rtAsset' desde GitHub Releases ($($fwUrlBase + $rtAsset)).`nPublica los paquetes con '.\tools\pack-framework.ps1 -Upload' o ejecuta el instalador dentro de la carpeta del proyecto.`nDetalle: $($_.Exception.Message)"
            }
        } finally {
            Remove-Item -LiteralPath $rtZip -Force -ErrorAction SilentlyContinue
        }
    }

    try {
        [System.IO.File]::WriteAllText($stateFile, ($localHashes | ConvertTo-Json), (New-Object System.Text.UTF8Encoding($false)))
    } catch { }

    if (-not (Test-Path -LiteralPath (Join-Path $edCacheDir "BOOTX64.EFI"))) {
        throw "No se encontraron los binarios compilados del Framework ($Edition) tras extraer los paquetes en $CacheRoot."
    }

    return [PSCustomObject]@{
        FrameworkRoot = $CacheRoot
        EditionDir    = $edCacheDir
        RuntimeDir    = $rtCacheDir
        ProfilesDir   = (Join-Path $CacheRoot "profiles")
    }
}

function Get-TapeOSExtractedBasePayload {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][object]$BaseInfo,
        [string]$RepoRoot = "",
        [string]$WorkRoot = "C:\TapeOS\cache",
        [string]$LocalArchiveOverride = "",
        [scriptblock]$DownloadProgress = $null,
        [scriptblock]$ExtractProgress = $null
    )

    $dlDir = Join-Path $WorkRoot "downloads"
    $tag = if ($BaseInfo.PSObject.Properties["BuildId"] -and $BaseInfo.BuildId) { "$($BaseInfo.Provider)-$($BaseInfo.Id)-$($BaseInfo.BuildId)" } else { "$($BaseInfo.Provider)-$($BaseInfo.Id)" }
    $payloadDir = Join-Path (Join-Path $WorkRoot "payloads") $tag
    New-Item -ItemType Directory -Path $dlDir -Force | Out-Null
    New-Item -ItemType Directory -Path $payloadDir -Force | Out-Null

    switch ($BaseInfo.PayloadKind) {
        "google-super" {
            $superImg = Join-Path $payloadDir "super.img"
            $superLay = Join-Path $payloadDir "super.layout"
            if ((Test-Path -LiteralPath $superImg) -and (Test-Path -LiteralPath $superLay) -and ((Get-Item -LiteralPath $superImg).Length -gt 100MB)) {
                if ($ExtractProgress) { & $ExtractProgress 100 1 1 }
                return $payloadDir
            }

            # Si las particiones ya estan extraidas en base_sources/<codename>/parts, construir super.img al vuelo sin redescargar
            $localPartsCandidates = New-Object System.Collections.Generic.List[string]
            if ($RepoRoot) { $localPartsCandidates.Add((Join-Path $RepoRoot "base_sources\$($BaseInfo.Codename)\parts")) }
            if ($PSScriptRoot) {
                try { $localPartsCandidates.Add([System.IO.Path]::GetFullPath((Join-Path $PSScriptRoot "..\..\..\base_sources\$($BaseInfo.Codename)\parts"))) } catch { }
            }
            foreach ($pdir in $localPartsCandidates) {
                if ($pdir -and (Test-Path -LiteralPath (Join-Path $pdir "system_a.img")) -and (Test-Path -LiteralPath (Join-Path $pdir "vendor_a.img"))) {
                    if ($DownloadProgress) { & $DownloadProgress 100 1 1 }
                    $act = [System.Action[int, long, long]]{
                        param($pct, $done, $tot)
                        if ($ExtractProgress) { & $ExtractProgress $pct $done $tot }
                    }
                    [TapeOSNativeImageEngine]::BuildSuperFromParts($pdir, $superImg, $superLay, $act)
                    return $payloadDir
                }
            }

            $archive = if ($LocalArchiveOverride -and (Test-Path -LiteralPath $LocalArchiveOverride)) {
                $LocalArchiveOverride
            } else {
                $dstZip = Join-Path $dlDir $BaseInfo.FileName
                Start-TapeOSDownload -Url $BaseInfo.Url -DestinationFile $dstZip -ExpectedMd5 $BaseInfo.Md5 -ExpectedSha1 $BaseInfo.Sha1 -ExpectedSha256 $BaseInfo.Sha256 -ProgressCallback $DownloadProgress
            }

            $act2 = [System.Action[int, long, long]]{
                param($pct, $done, $tot)
                if ($ExtractProgress) { & $ExtractProgress $pct $done $tot }
            }
            [TapeOSNativeImageEngine]::ExtractGoogleSuperFromArchive($archive, $superImg, $superLay, $act2)
            return $payloadDir
        }

        "gpt-rootfs" {
            $rootfsImg = Join-Path $payloadDir "rootfs.img"
            if ((Test-Path -LiteralPath $rootfsImg) -and ((Get-Item -LiteralPath $rootfsImg).Length -gt 100MB)) {
                if ($ExtractProgress) { & $ExtractProgress 100 1 1 }
                return $payloadDir
            }

            $archive = if ($LocalArchiveOverride -and (Test-Path -LiteralPath $LocalArchiveOverride)) {
                $LocalArchiveOverride
            } else {
                $dstArc = Join-Path $dlDir $BaseInfo.FileName
                Start-TapeOSDownload -Url $BaseInfo.Url -DestinationFile $dstArc -ExpectedMd5 $BaseInfo.Md5 -ExpectedSha1 $BaseInfo.Sha1 -ExpectedSha256 $BaseInfo.Sha256 -ProgressCallback $DownloadProgress
            }

            $act3 = [System.Action[int, long, long]]{
                param($pct, $done, $tot)
                if ($ExtractProgress) { & $ExtractProgress $pct $done $tot }
            }
            [TapeOSNativeImageEngine]::ExtractGptRootfsFromArchive($archive, $rootfsImg, $act3)
            return $payloadDir
        }

        "iso-aosp" {
            foreach ($cand in @("system.efs", "system.sfs", "system.img")) {
                $cp = Join-Path $payloadDir $cand
                if ((Test-Path -LiteralPath $cp) -and ((Get-Item -LiteralPath $cp).Length -gt 50MB)) {
                    if ($ExtractProgress) { & $ExtractProgress 100 1 1 }
                    return $payloadDir
                }
            }

            $mirror = if ($BaseInfo.PSObject.Properties["MirrorUrl"]) { [string]$BaseInfo.MirrorUrl } else { "" }
            $archive = if ($LocalArchiveOverride -and (Test-Path -LiteralPath $LocalArchiveOverride)) {
                $LocalArchiveOverride
            } else {
                $dstIso = Join-Path $dlDir $BaseInfo.FileName
                Start-TapeOSDownload -Url $BaseInfo.Url -DestinationFile $dstIso -ExpectedMd5 $BaseInfo.Md5 -ExpectedSha256 $BaseInfo.Sha256 -FallbackUrl $mirror -ProgressCallback $DownloadProgress
            }

            $act4 = [System.Action[int, long, long]]{
                param($pct, $done, $tot)
                if ($ExtractProgress) { & $ExtractProgress $pct $done $tot }
            }
            $null = [TapeOSNativeImageEngine]::ExtractIsoAospPayloads($archive, $payloadDir, $act4)
            return $payloadDir
        }
    }
    throw "Tipo de payload no soportado: $($BaseInfo.PayloadKind)"
}

function Copy-TapeOSDirectoryFast {
    param(
        [Parameter(Mandatory = $true)][string]$SourceDir,
        [Parameter(Mandatory = $true)][string]$DestDir
    )
    if (-not (Test-Path -LiteralPath $SourceDir)) { return }
    New-Item -ItemType Directory -Path $DestDir -Force | Out-Null
    $rc = Get-Command robocopy.exe -ErrorAction SilentlyContinue
    if ($rc) {
        $null = & robocopy.exe $SourceDir $DestDir /E /NFL /NDL /NJH /NJS /NP /R:2 /W:1 /MT:8
        if ($LASTEXITCODE -ge 8) {
            throw "Error copiando directorio $SourceDir -> $DestDir (robocopy exit $LASTEXITCODE)"
        }
    } else {
        Copy-Item -Path (Join-Path $SourceDir "*") -Destination $DestDir -Recurse -Force
    }
}

function Copy-TapeOSFileWithProgress {
    param(
        [Parameter(Mandatory = $true)][string]$SourceFile,
        [Parameter(Mandatory = $true)][string]$DestFile,
        [scriptblock]$OnFileProgress = $null
    )
    $parent = Split-Path -Parent $DestFile
    if ($parent -and -not (Test-Path -LiteralPath $parent)) {
        New-Item -ItemType Directory -Path $parent -Force | Out-Null
    }
    $total = (New-Object System.IO.FileInfo($SourceFile)).Length
    $inFs = [System.IO.File]::OpenRead($SourceFile)
    $outFs = [System.IO.File]::Create($DestFile)
    try {
        $buf = New-Object byte[] (4MB)
        $done = 0L
        $lastPct = -1
        while (($r = $inFs.Read($buf, 0, $buf.Length)) -gt 0) {
            $outFs.Write($buf, 0, $r)
            $done += [int64]$r
            if ($OnFileProgress -and $total -gt 0) {
                $pct = [int](($done * 100L) / $total)
                if ($pct -ne $lastPct) {
                    $lastPct = $pct
                    & $OnFileProgress $pct ([int64]$done) ([int64]$total)
                }
            }
        }
        $outFs.Flush()
    } finally {
        $outFs.Close()
        $inFs.Close()
    }
}

function Install-TapeOSFrameworkAndPayloadToVolumes {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string]$EfiLetter,
        [Parameter(Mandatory = $true)][string]$SysLetter,
        [Parameter(Mandatory = $true)][ValidateSet("free", "full", "igpu", "dgpu")][string]$Edition,
        [Parameter(Mandatory = $true)][object]$FrameworkTree,
        [Parameter(Mandatory = $true)][string]$PayloadDir,
        [string]$OptionsCsv = "",
        [string[]]$Profiles = @(),
        [string[]]$BlockedModules = @(),
        [scriptblock]$VolumeProgress = $null
    )
    if ($Edition -in @("igpu", "dgpu")) { $Edition = "full" }

    $efiRoot = $EfiLetter.TrimEnd('\') + "\"
    $sysRoot = $SysLetter.TrimEnd('\') + "\"
    $edDir   = $FrameworkTree.EditionDir
    $rtDir   = $FrameworkTree.RuntimeDir
    $prDir   = $FrameworkTree.ProfilesDir

    $grubCfg = New-TapeOSGrubConfig -Edition $Edition -OptionsCsv $OptionsCsv -BlockedModules $BlockedModules
    $runCfg  = New-TapeOSRuntimeConfig -Edition $Edition -Profiles $Profiles -BlockedModules $BlockedModules
    $utf8NoBom = New-Object System.Text.UTF8Encoding($false)

    # 1) Volumen EFI (TAPEOS_EFI): instalar GRUB UEFI en BOOTX64.EFI y kernel en KERNELX64.EFI
    if ($VolumeProgress) { & $VolumeProgress 5 "Instalando cargador GRUB UEFI + BIOS y kernel $Edition ..." }
    New-Item -ItemType Directory -Path (Join-Path $efiRoot "EFI\BOOT") -Force | Out-Null
    New-Item -ItemType Directory -Path (Join-Path $efiRoot "boot\grub") -Force | Out-Null
    $grubEfi = Join-Path $rtDir "efi\grubx64.efi"
    if (Test-Path -LiteralPath $grubEfi) {
        Copy-Item -LiteralPath $grubEfi -Destination (Join-Path $efiRoot "EFI\BOOT\BOOTX64.EFI") -Force
        Copy-Item -LiteralPath (Join-Path $edDir "BOOTX64.EFI") -Destination (Join-Path $efiRoot "EFI\BOOT\KERNELX64.EFI") -Force
    } else {
        Copy-Item -LiteralPath (Join-Path $edDir "BOOTX64.EFI") -Destination (Join-Path $efiRoot "EFI\BOOT\BOOTX64.EFI") -Force
        Copy-Item -LiteralPath (Join-Path $edDir "BOOTX64.EFI") -Destination (Join-Path $efiRoot "EFI\BOOT\KERNELX64.EFI") -Force
    }
    [System.IO.File]::WriteAllText((Join-Path $efiRoot "EFI\BOOT\grub.cfg"), $grubCfg, $utf8NoBom)
    [System.IO.File]::WriteAllText((Join-Path $efiRoot "boot\grub\grub.cfg"), $grubCfg, $utf8NoBom)
    $splash = Join-Path $rtDir "display\bootsplash.png"
    if (Test-Path -LiteralPath $splash) {
        Copy-Item -LiteralPath $splash -Destination (Join-Path $efiRoot "boot\grub\bootsplash.png") -Force
    }

    # 2) Volumen de sistema + Framework TapeOS (TAPEOS)
    $tRoot = Join-Path $sysRoot "tapeos"
    New-Item -ItemType Directory -Path (Join-Path $sysRoot "EFI\BOOT") -Force | Out-Null
    New-Item -ItemType Directory -Path (Join-Path $tRoot "logs") -Force | Out-Null
    Copy-Item -LiteralPath (Join-Path $edDir "BOOTX64.EFI") -Destination (Join-Path $sysRoot "EFI\BOOT\BOOTX64.EFI") -Force
    $busy = Join-Path $rtDir "busybox"
    if (Test-Path -LiteralPath $busy) {
        Copy-Item -LiteralPath $busy -Destination (Join-Path $sysRoot "busybox") -Force
    }
    [System.IO.File]::WriteAllText((Join-Path $tRoot "tapeos.cfg"), $runCfg, $utf8NoBom)

    if ($VolumeProgress) { & $VolumeProgress 15 "Copiando arbol de modulos 6.18.21-tapeos-$Edition y 67 perfiles ..." }
    Copy-TapeOSDirectoryFast -SourceDir (Join-Path $edDir "modules") -DestDir (Join-Path $tRoot "modules")
    Copy-TapeOSDirectoryFast -SourceDir (Join-Path $edDir "kmod")    -DestDir (Join-Path $tRoot "kmod")
    Copy-TapeOSDirectoryFast -SourceDir $prDir                       -DestDir (Join-Path $tRoot "profiles")

    $rtFiles = @(
        "stage0_init.sh", "load_profiles.sh", "hwdetect.sh", "hook.sh", "optimize.sh",
        "mask_vendor_modules.sh", "native_zygote.sh", "apex_patch.sh", "early_patch.sh",
        "install.sh", "crossystem", "system_ext_manifest.xml", "bootdisk.img",
        "tapeos_lid_open", "soft_gk", "tapeos_fp", "tapeos_ddcci", "tapeos_splash", "tapeos_patch_diag"
    )
    foreach ($rf in $rtFiles) {
        $src = Join-Path $rtDir $rf
        if (Test-Path -LiteralPath $src) {
            Copy-Item -LiteralPath $src -Destination (Join-Path $tRoot $rf) -Force
        }
    }
    foreach ($bf in @("mbr_boot.bin", "core_gap.bin")) {
        $bsrc = Join-Path $rtDir "bios\$bf"
        if (Test-Path -LiteralPath $bsrc) {
            Copy-Item -LiteralPath $bsrc -Destination (Join-Path $tRoot $bf) -Force
        }
    }

    if ($VolumeProgress) { & $VolumeProgress 35 "Copiando firmware, drivers Vulkan y utilidades del runtime ..." }
    $rtDirs = @("audio", "display", "vulkan", "patched", "firmware", "ksu", "installer", "surface", "thermal", "a11y")
    $dIdx = 0
    foreach ($rd in $rtDirs) {
        $dIdx++
        $dsrc = Join-Path $rtDir $rd
        if (Test-Path -LiteralPath $dsrc) {
            Copy-TapeOSDirectoryFast -SourceDir $dsrc -DestDir (Join-Path $tRoot $rd)
        }
        if ($VolumeProgress) {
            & $VolumeProgress ([int](35 + ($dIdx * 20 / $rtDirs.Count))) "Copiando runtime/$rd ..."
        }
    }

    # 3) Copiar el payload de la imagen base descargada
    $payloadFiles = @(Get-ChildItem -LiteralPath $PayloadDir -File)
    [int64]$totPayload = 0L
    foreach ($pf in $payloadFiles) { $totPayload += [int64]$pf.Length }
    [int64]$copiedBase = 0L
    foreach ($pf in $payloadFiles) {
        [int64]$fileStart = $copiedBase
        $pfName = [string]$pf.Name
        Copy-TapeOSFileWithProgress -SourceFile $pf.FullName -DestFile (Join-Path $tRoot $pfName) -OnFileProgress {
            param([int]$pct, [int64]$bytesDone, [int64]$bytesTot)
            if ($VolumeProgress -and $totPayload -gt 0) {
                $overall = [int](55 + ((($fileStart + $bytesDone) * 42L) / $totPayload))
                $mbDone = [math]::Round(($fileStart + $bytesDone) / 1MB, 0)
                $mbTot  = [math]::Round($totPayload / 1MB, 0)
                & $VolumeProgress $overall "Inyectando imagen base ($pfName): $mbDone / $mbTot MB"
            }
        }
        $copiedBase += [int64]$pf.Length
    }

    if ($VolumeProgress) { & $VolumeProgress 98 "Sincronizando volumenes ..." }
}

function Find-TapeOSTwoFreeDriveLetters {
    $used = @(Get-Volume | Where-Object { $_.DriveLetter } | ForEach-Object { [string]$_.DriveLetter })
    $free = New-Object System.Collections.Generic.List[string]
    foreach ($c in 'R','S','T','U','V','W','X','Y','Z','M','N','O','P','Q') {
        if ($used -notcontains $c) { $free.Add($c) }
        if ($free.Count -ge 2) { break }
    }
    if ($free.Count -lt 2) { throw "Se necesitan al menos 2 letras de unidad libres para formatear los volumenes de TapeOS." }
    return @($free[0], $free[1])
}

function Invoke-TapeOSBuildUsbFromUpstream {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string]$PhysicalDriveId,
        [Parameter(Mandatory = $true)][ValidateSet("free", "full", "igpu", "dgpu")][string]$Edition,
        [Parameter(Mandatory = $true)][object]$BaseInfo,
        [string]$RepoRoot = "",
        [string]$LocalArchiveOverride = "",
        [string]$OptionsCsv = "",
        [string[]]$Profiles = @(),
        [string[]]$BlockedModules = @(),
        [scriptblock]$StageProgress = $null
    )
    if ($Edition -in @("igpu", "dgpu")) { $Edition = "full" }

    $diskNumber = [int]([regex]::Match($PhysicalDriveId, '\d+$').Value)
    $checkDisk = Get-Disk -Number $diskNumber -ErrorAction Stop
    if ($checkDisk.IsSystem -or $checkDisk.IsBoot) {
        throw "SEGURIDAD: $PhysicalDriveId es un disco del sistema Windows."
    }
    $allowed = @(Get-TapeOSUsbDrives | Select-Object -ExpandProperty DeviceID)
    if ($allowed -notcontains $PhysicalDriveId) {
        throw "SEGURIDAD: $PhysicalDriveId no esta en la lista de unidades USB externas permitidas."
    }
    if ($checkDisk.Size -lt 7GB) {
        throw "El pendrive $PhysicalDriveId es demasiado pequeno ($([math]::Round($checkDisk.Size / 1GB, 1)) GB); se recomiendan 8 GB o mas."
    }

    # 1) Localizar/descargar Framework
    if ($StageProgress) { & $StageProgress 3 "Verificando el Framework de TapeOS ($Edition) ..." }
    $fw = Resolve-TapeOSFrameworkTree -Edition $Edition -RepoRoot $RepoRoot -ProgressCallback {
        param($pct, $recv, $tot)
        if ($StageProgress) { & $StageProgress ([int](3 + $pct * 0.07)) ("Descargando Framework ($Edition): $([math]::Round($recv / 1MB, 0)) MB") }
    }

    # 2) Descargar imagen oficial y extraer payload base
    $payloadDir = Get-TapeOSExtractedBasePayload -BaseInfo $BaseInfo -RepoRoot $RepoRoot -LocalArchiveOverride $LocalArchiveOverride `
        -DownloadProgress {
            param($pct, $recv, $tot)
            if ($StageProgress) {
                $mb = [math]::Round($recv / 1MB, 0)
                $totStr = if ($tot -gt 0) { " / $([math]::Round($tot / 1MB, 0)) MB" } else { " MB" }
                & $StageProgress ([int](10 + $pct * 0.35)) "Descargando $($BaseInfo.FileName) ($($BaseInfo.Provider)): ${mb}${totStr}"
            }
        } `
        -ExtractProgress {
            param($pct, $done, $tot)
            if ($StageProgress) {
                & $StageProgress ([int](45 + $pct * 0.22)) "Extrayendo sistema de $($BaseInfo.FileName): $pct %"
            }
        }

    # 3) Particionar el pendrive (MBR dual UEFI + BIOS Legacy, FAT32 <= 16 GiB para compatibilidad universal)
    if ($StageProgress) { & $StageProgress 68 "Particionando y formateando $PhysicalDriveId ..." }
    $letters = Find-TapeOSTwoFreeDriveLetters
    $lEfi = $letters[0]
    $lSys = $letters[1]

    $diskMB = [int][math]::Floor($checkDisk.Size / 1MB)
    $efiMB = 256
    # Limitar TAPEOS a <= 16384 MB para que format fs=fat32 quick funcione en pendrives de 64/128/512 GB
    $sysMB = [math]::Min(16384, ($diskMB - $efiMB - 32))
    if ($sysMB -lt 5120) { throw "Espacio util insuficiente en $PhysicalDriveId ($diskMB MB)." }

    try {
        $oldParts = @(Get-Partition -DiskNumber $diskNumber -ErrorAction SilentlyContinue)
        foreach ($op in $oldParts) {
            foreach ($ap in @($op.AccessPaths)) {
                if ($ap -like '\\?\Volume{*}\') { $null = & mountvol.exe "$ap" /p 2>&1 }
            }
        }
    } catch { }

    $dpFile = Join-Path $env:TEMP ("tapeos-usbpart-" + $diskNumber + ".txt")
    $dpCmds = @(
        "select disk $diskNumber",
        "clean",
        "convert mbr",
        "create partition primary size=$efiMB offset=1024",
        "active",
        "format fs=fat32 label=`"TAPEOS_EFI`" quick",
        "assign letter=$lEfi",
        "create partition primary size=$sysMB",
        "format fs=fat32 label=`"TAPEOS`" quick",
        "assign letter=$lSys"
    ) -join "`r`n"

    try {
        Set-Content -Path $dpFile -Value $dpCmds -Encoding ASCII
        $dpOut = (& diskpart.exe /s $dpFile 2>&1 | Out-String)
        if ($LASTEXITCODE -ne 0) {
            throw "diskpart fallo preparando el pendrive: $dpOut"
        }
    } finally {
        Remove-Item -LiteralPath $dpFile -Force -ErrorAction SilentlyContinue
    }
    Start-Sleep -Seconds 2

    # 4) Inyectar Framework + Payload extraido
    try {
        Install-TapeOSFrameworkAndPayloadToVolumes -EfiLetter "${lEfi}:" -SysLetter "${lSys}:" `
            -Edition $Edition -FrameworkTree $fw -PayloadDir $payloadDir `
            -OptionsCsv $OptionsCsv -Profiles $Profiles -BlockedModules $BlockedModules -VolumeProgress {
                param($p, $msg)
                if ($StageProgress) { & $StageProgress ([int](70 + $p * 0.26)) $msg }
            }
    } finally {
        foreach ($let in @($lEfi, $lSys)) {
            try {
                $part = Get-Partition -DriveLetter $let -ErrorAction SilentlyContinue
                if ($part) {
                    Remove-PartitionAccessPath -DiskNumber $diskNumber -PartitionNumber $part.PartitionNumber -AccessPath "${let}:\" -ErrorAction SilentlyContinue
                }
            } catch { }
        }
    }

    # 5) Desmontar volumenes y escribir sectores MBR Legacy (mbr_boot.bin + core_gap.bin) preservando la tabla MBR
    if ($StageProgress) { & $StageProgress 97 "Instalando codigo de arranque dual MBR + UEFI ..." }
    $mbrBin = Join-Path $fw.RuntimeDir "bios\mbr_boot.bin"
    $gapBin = Join-Path $fw.RuntimeDir "bios\core_gap.bin"
    if (Test-Path -LiteralPath $mbrBin) {
        try {
            $curParts = @(Get-Partition -DiskNumber $diskNumber -ErrorAction SilentlyContinue)
            foreach ($cp in $curParts) {
                foreach ($ap in @($cp.AccessPaths)) {
                    if ($ap -like '\\?\Volume{*}\') { $null = & mountvol.exe "$ap" /p 2>&1 }
                }
            }
            Start-Sleep -Milliseconds 600
            [TapeOSNativeImageEngine]::WriteMbrBootSectors($PhysicalDriveId, $mbrBin, $gapBin)
        } catch {
            Write-Warning "El arranque UEFI quedo listo, pero no se pudo inyectar el sector MBR Legacy: $_"
        }
    }

    if ($StageProgress) { & $StageProgress 100 "Pendrive TapeOS ($Edition + $($BaseInfo.Id)) completado." }
    return [PSCustomObject]@{
        Target     = $PhysicalDriveId
        Edition    = $Edition
        Provider   = $BaseInfo.Provider
        BaseId     = $BaseInfo.Id
        Profiles   = ($Profiles -join " ")
    }
}

function New-TapeOSImageFromUpstream {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][ValidateSet("free", "full", "igpu", "dgpu")][string]$Edition,
        [Parameter(Mandatory = $true)][object]$BaseInfo,
        [string]$OutputDir = "",
        [string]$RepoRoot = "",
        [string]$LocalArchiveOverride = "",
        [string]$OptionsCsv = "",
        [string[]]$Profiles = @(),
        [string[]]$BlockedModules = @(),
        [scriptblock]$StageProgress = $null
    )
    if ($Edition -in @("igpu", "dgpu")) { $Edition = "full" }

    if (-not $OutputDir) {
        $OutputDir = if ($RepoRoot -and (Test-Path -LiteralPath $RepoRoot)) { Join-Path $RepoRoot "dist" } else { "C:\TapeOS\images" }
    }
    New-Item -ItemType Directory -Path $OutputDir -Force | Out-Null

    if ($StageProgress) { & $StageProgress 3 "Verificando el Framework de TapeOS ($Edition) ..." }
    $fw = Resolve-TapeOSFrameworkTree -Edition $Edition -RepoRoot $RepoRoot -ProgressCallback {
        param($pct, $recv, $tot)
        if ($StageProgress) { & $StageProgress ([int](3 + $pct * 0.07)) ("Descargando Framework ($Edition): $([math]::Round($recv / 1MB, 0)) MB") }
    }

    $payloadDir = Get-TapeOSExtractedBasePayload -BaseInfo $BaseInfo -RepoRoot $RepoRoot -LocalArchiveOverride $LocalArchiveOverride `
        -DownloadProgress {
            param($pct, $recv, $tot)
            if ($StageProgress) {
                $mb = [math]::Round($recv / 1MB, 0)
                $totStr = if ($tot -gt 0) { " / $([math]::Round($tot / 1MB, 0)) MB" } else { " MB" }
                & $StageProgress ([int](10 + $pct * 0.35)) "Descargando $($BaseInfo.FileName) ($($BaseInfo.Provider)): ${mb}${totStr}"
            }
        } `
        -ExtractProgress {
            param($pct, $done, $tot)
            if ($StageProgress) {
                & $StageProgress ([int](45 + $pct * 0.22)) "Extrayendo sistema de $($BaseInfo.FileName): $pct %"
            }
        }

    $stamp = Get-Date -Format "yyyyMMdd"
    $imgName = "TapeOS-$Edition-$($BaseInfo.Id)-$stamp.img"
    $outImg = Join-Path $OutputDir $imgName
    $tmpVhd = Join-Path $OutputDir ("TapeOS-tmp-" + [guid]::NewGuid().ToString("N") + ".vhd")

    $payloadBytes = 0L
    foreach ($pf in (Get-ChildItem -LiteralPath $payloadDir -File)) { $payloadBytes += $pf.Length }
    $sysMB = [math]::Max(6144, [int][math]::Ceiling(($payloadBytes / 1MB) + 2300))
    $efiMB = 256
    $totMB = $efiMB + $sysMB + 8

    $letters = Find-TapeOSTwoFreeDriveLetters
    $lEfi = $letters[0]
    $lSys = $letters[1]

    if ($StageProgress) { & $StageProgress 68 "Creando imagen virtual de $totMB MB ..." }
    $dpCreate = Join-Path $env:TEMP ("tapeos-vhdcreate-" + [guid]::NewGuid().ToString("N") + ".txt")
    $dpDetach = Join-Path $env:TEMP ("tapeos-vhddetach-" + [guid]::NewGuid().ToString("N") + ".txt")
    $attached = $false

    try {
        $createCmds = @(
            "create vdisk file=`"$tmpVhd`" maximum=$totMB type=fixed",
            "select vdisk file=`"$tmpVhd`"",
            "attach vdisk",
            "convert mbr",
            "create partition primary size=$efiMB offset=1024",
            "active",
            "format fs=fat32 label=`"TAPEOS_EFI`" quick",
            "assign letter=$lEfi",
            "create partition primary size=$sysMB",
            "format fs=fat32 label=`"TAPEOS`" quick",
            "assign letter=$lSys"
        ) -join "`r`n"
        Set-Content -Path $dpCreate -Value $createCmds -Encoding ASCII
        $dpOut = (& diskpart.exe /s $dpCreate 2>&1 | Out-String)
        if ($LASTEXITCODE -ne 0) {
            throw "diskpart no pudo crear el contenedor de imagen: $dpOut"
        }
        $attached = $true
        Start-Sleep -Seconds 2

        Install-TapeOSFrameworkAndPayloadToVolumes -EfiLetter "${lEfi}:" -SysLetter "${lSys}:" `
            -Edition $Edition -FrameworkTree $fw -PayloadDir $payloadDir `
            -OptionsCsv $OptionsCsv -Profiles $Profiles -BlockedModules $BlockedModules -VolumeProgress {
                param($p, $msg)
                if ($StageProgress) { & $StageProgress ([int](70 + $p * 0.25)) $msg }
            }

        Set-Content -Path $dpDetach -Value ("select vdisk file=`"$tmpVhd`"`r`ndetach vdisk") -Encoding ASCII
        $null = & diskpart.exe /s $dpDetach 2>&1
        $attached = $false
        Start-Sleep -Seconds 1

        # Un VHD fijo es una imagen cruda sector a sector seguida de un trailer de 512 bytes:
        # truncar los 512 bytes finales produce un .img crudo exacto.
        $fs = New-Object System.IO.FileStream($tmpVhd, [System.IO.FileMode]::Open, [System.IO.FileAccess]::ReadWrite, [System.IO.FileShare]::None)
        try {
            if ($fs.Length -gt 512) { $fs.SetLength($fs.Length - 512) }
        } finally {
            $fs.Close()
        }

        if (Test-Path -LiteralPath $outImg) { Remove-Item -LiteralPath $outImg -Force }
        Move-Item -LiteralPath $tmpVhd -Destination $outImg -Force

        $mbrBin = Join-Path $fw.RuntimeDir "bios\mbr_boot.bin"
        $gapBin = Join-Path $fw.RuntimeDir "bios\core_gap.bin"
        if (Test-Path -LiteralPath $mbrBin) {
            [TapeOSNativeImageEngine]::WriteMbrBootSectors($outImg, $mbrBin, $gapBin)
        }

        $sha = (Get-FileHash -LiteralPath $outImg -Algorithm SHA256).Hash.ToLower()
        [System.IO.File]::WriteAllText("$outImg.sha256", "$sha  $imgName`n", (New-Object System.Text.UTF8Encoding($false)))
        if ($StageProgress) { & $StageProgress 100 "Imagen lista: $outImg" }
        return $outImg
    } finally {
        Remove-Item -LiteralPath $dpCreate -Force -ErrorAction SilentlyContinue
        if ($attached -and (Test-Path -LiteralPath $tmpVhd)) {
            try {
                Set-Content -Path $dpDetach -Value ("select vdisk file=`"$tmpVhd`"`r`ndetach vdisk") -Encoding ASCII
                $null = & diskpart.exe /s $dpDetach 2>&1
            } catch { }
        }
        Remove-Item -LiteralPath $dpDetach -Force -ErrorAction SilentlyContinue
        if (Test-Path -LiteralPath $tmpVhd) { Remove-Item -LiteralPath $tmpVhd -Force -ErrorAction SilentlyContinue }
    }
}

Export-ModuleMember -Function Get-TapeOSFrameworkBaseUrl, Resolve-TapeOSFrameworkTree,
    Expand-TapeOSZipOverwrite, Resolve-TapeOSReleaseAssetFallbackUrl,
    Get-TapeOSExtractedBasePayload, Install-TapeOSFrameworkAndPayloadToVolumes,
    Invoke-TapeOSBuildUsbFromUpstream, New-TapeOSImageFromUpstream
