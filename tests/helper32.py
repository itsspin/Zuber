"""Offline Windows integration checks. Compile the real sync engine with a fake feed."""
import json
import os
from pathlib import Path
import subprocess
import tempfile
import time
import unittest


HELPER = Path(__file__).resolve().parents[1] / "Helper"
FRAMEWORK = Path(os.environ.get("WINDIR", "C:/Windows")) / "Microsoft.NET"
CSC = next((p for p in (FRAMEWORK / arch / "v4.0.30319/csc.exe"
                        for arch in ("Framework64", "Framework")) if p.is_file()), None)
LIST = "list/US-PvE/H.json"
HARNESS = """
using System;
using System.IO;
using System.Collections.Generic;
using System.Web.Script.Serialization;
using ZuberHelper;

class TestSync {
    static void Main(string[] args) {
        try { Run(args); }
        catch (IOException e) { Console.Error.WriteLine(e.Message); Environment.ExitCode = 2; }
    }

    static void Run(string[] args) {
        var calls = new List<string>();
        Sync.Fetch = path => {
            calls.Add(path);
            string file = path == "list/US-PvE/H.json" ? "list.json" : "servers.json";
            if (!File.Exists(file)) throw new IOException("Offline fixture");
            return File.ReadAllText(file);
        };
        var r = Sync.Run(args[0], bool.Parse(args[1]), bool.Parse(args[2]), "US-PvE", "H");
        Console.WriteLine(new JavaScriptSerializer().Serialize(new {
            r.Local, r.Imported, r.Drivers, r.Routes, r.Servers, r.Installed, r.Changed,
            r.ListDrivers, r.Riders, r.Clickers, r.Recent, calls
        }));
    }
}
"""


@unittest.skipUnless(CSC, "Requires Windows .NET Framework compiler")
class Helper(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        folder = tempfile.TemporaryDirectory()
        cls.addClassCleanup(folder.cleanup)
        src = Path(folder.name) / "TestSync.cs"
        src.write_text(HARNESS, encoding="utf8")
        cls.exe = src.with_suffix(".exe")
        subprocess.run([CSC, "/nologo", "/r:System.Web.Extensions.dll", "/out:" + str(cls.exe),
                        src, HELPER / "Reader.cs", HELPER / "Sync.cs", HELPER / "Feed.cs"], check=True)

    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.tmp = Path(folder.name)
        self.root = self.tmp / "_forever_"
        self.addons = self.root / "Interface/AddOns"
        self.output = self.addons / "ZuberHelper"
        self.data = self.output / "Data.lua"
        self.shared = self.addons / "WuberHelper/Data.lua"
        self.history = self.root / "WTF/Account/Test/SavedVariables/ZuberHelper.lua"
        self.put(self.addons / "Zuber/Zuber.toc", "## Interface: 16001\n## Version: 3.2.0\n")
        t = self.now = int(time.time()) - 60
        self.local = f'''ZuberHelperHistory = {{
            "FH|{t}|Z|Local Mage|Undercity", -- [1]
            "FH|{t}|R|2", -- [2]
        }}'''
        self.fallback = f'''WuberHelperData = {{v=1, made={t}, checked={t}, ["US-PvE"]={{
            H={{"Older Mage|d|{t}|0", "No Rider|r|{t}|0", "No Helper|c|{t}|0"}} }} }}'''
        self.feed = dict(v=1, made=t, realm="US-PvE", faction="H", names=[["Good Mage", "d", t, 0]],
                         channels=dict(live="WuberLiftH", made=t))

    def put(self, path, content):
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(content, encoding="utf8")

    def sync(self, shared=True, write=True):
        out = subprocess.check_output([self.exe, self.root, str(shared), str(write)], cwd=self.tmp,
                                      stderr=subprocess.STDOUT, timeout=15)
        result = json.loads(out)
        self.assertLessEqual(set(result["calls"]), {LIST, "servers"} if shared else set())
        return result

    def test_native_only_and_preview(self):
        self.put(self.history, self.local)
        self.put(self.shared, self.fallback)
        before = set(self.root.rglob("*"))
        self.assertEqual(self.sync(False, False)["Drivers"], 1)
        self.assertEqual(set(self.root.rglob("*")), before)
        r = self.sync(False)
        self.assertEqual((r["Local"], r["Drivers"], r["Routes"], r["Imported"]), (1, 1, 1, 0))
        self.assertTrue(r["Installed"] and r["Changed"])
        self.assertEqual({p.name for p in self.output.iterdir()}, {"Data.lua", "ZuberHelper.toc"})
        text = self.data.read_text(encoding="utf-8-sig")
        self.assertIn("Local Mage", text)
        self.assertNotIn("Older Mage", text)
        self.assertFalse(self.sync(False)["Changed"])
        self.assertEqual(self.history.read_text(encoding="utf8"), self.local)
        self.assertEqual(self.shared.read_text(encoding="utf8"), self.fallback)

    def test_public_only_and_validation(self):
        t = self.now
        self.feed["names"].extend([["Good Mage", "d", t - 10, 0], ["No Rider", "r", t, 0],
                                   ["Too Old", "d", t - 49 * 3600, 0], ["Future Mage", "d", t + 600, 0],
                                   ['Joe" }; print("unsafe") --', "d", t, 0]])
        self.put(self.tmp / "list.json", json.dumps(self.feed))
        self.put(self.tmp / "servers.json", json.dumps(dict(v=1, made=t, servers={"1234": "US-PvE"})))
        self.assertFalse(self.sync(write=False)["calls"])
        self.assertFalse(self.output.exists())
        r = self.sync()
        self.assertEqual(set(r["calls"]), {LIST, "servers"})
        self.assertEqual((r["Imported"], r["Drivers"], r["Routes"], r["Servers"]), (2, 2, 1, 1))
        self.assertEqual((r["Recent"],r["ListDrivers"],r["Riders"]), (1,2,1))
        self.assertFalse(self.shared.parent.exists())
        text = self.data.read_text(encoding="utf-8-sig")
        self.assertIn("ZuberHelperData", text)
        self.assertIn("FH|" + str(t) + "|I|Good Mage|", text)
        self.assertIn("FH|" + str(t) + "|P|2", text)
        self.assertIn('[1234]="F"', text)
        self.assertIn("Too Old", text)
        self.assertNotRegex(text, "No Rider|Future Mage|unsafe")

    def test_full_directory_counts_and_cache(self):
        def names(prefix, count, role):
            return [[prefix+" "+chr(65+i//26)+chr(65+i%26),role,
                     self.now if i<70 else self.now-4*86400 if i<108 else 0,0]
                    for i in range(count)]
        drivers=names("Driver",141,"d")
        self.feed["names"]=drivers+names("Rider",378,"r")+names("Helper",93,"c")
        self.put(self.tmp / "list.json", json.dumps(self.feed))
        r=self.sync()
        self.assertEqual((r["ListDrivers"],r["Riders"],r["Clickers"]),(141,378,93))
        self.assertEqual((r["Drivers"],r["Imported"],r["Recent"]),(141,141,70))
        data=self.data.read_text(encoding="utf8")
        self.assertNotRegex(data, r"Rider [A-Z]|\|Helper [A-Z]")
        for name,_,stamp,_ in drivers:
            self.assertIn(f"FH|{stamp}|I|{name}|",data)
        self.put(self.tmp / "list.json", "{")
        for cached in (self.sync(write=False),self.sync()):
            for field in ("ListDrivers","Riders","Clickers","Recent","Imported"):
                self.assertEqual(cached[field], r[field])
            self.assertFalse(cached["Changed"])
        self.feed["names"]=[]
        self.put(self.tmp / "list.json", json.dumps(self.feed))
        self.assertEqual(self.sync()["Drivers"],0)
        self.assertNotIn("|I|",self.data.read_text(encoding="utf8"))

    def test_painting(self):
        paint = self.exe.with_name("HelperPaint.exe")
        subprocess.run([CSC, "/nologo", "/codepage:65001", "/r:System.Web.Extensions.dll",
                        "/r:System.Drawing.dll", "/r:System.Windows.Forms.dll", "/out:"+str(paint),
                        Path(__file__).with_name("helper_paint.cs"), HELPER / "Dashboard.cs",
                        HELPER / "Reader.cs", HELPER / "Sync.cs", HELPER / "Feed.cs"], check=True)
        subprocess.run([paint], check=True, timeout=30)

    def test_offline_fallback_and_public_replacement(self):
        self.put(self.history, self.local)
        self.put(self.shared, self.fallback)
        self.assertEqual(self.sync()["Drivers"], 2)
        self.assertIn("Older Mage", self.data.read_text(encoding="utf8"))
        self.put(self.tmp / "list.json", json.dumps(self.feed))
        self.assertEqual(self.sync()["Drivers"], 2)
        text = self.data.read_text(encoding="utf8")
        self.assertIn("Good Mage", text)
        self.assertIn("Local Mage", text)
        self.assertNotIn("Older Mage", text)
        self.put(self.tmp / "list.json", "{truncated")
        self.assertFalse(self.sync()["Changed"])
        self.assertEqual(self.sync(False)["Drivers"], 1)
        self.assertNotIn("Good Mage", self.data.read_text(encoding="utf8"))

    def test_fail_closed(self):
        self.put(self.shared, self.fallback + '\nprint("unsafe")')
        self.put(self.history, self.local[:-1] + "fn() }")
        for change in (dict(realm="EU-PvE"), dict(faction="A"), dict(made=self.now - 86401),
                       dict(made=self.now + 600), dict(v=99)):
            with self.subTest(change=change):
                self.put(self.tmp / "list.json", json.dumps({**self.feed, **change}))
                r = self.sync()
                self.assertIn(LIST, r["calls"])
                self.assertEqual(r["Drivers"], 0)

    def test_preserve_unrelated_data(self):
        self.put(self.data, "ExistingAddon = {}")
        with self.assertRaises(subprocess.CalledProcessError) as err:
            self.sync(False)
        self.assertEqual(err.exception.returncode, 2)
        self.assertEqual(self.data.read_text(encoding="utf8"), "ExistingAddon = {}")

    def test_withdrawals_and_world_boundaries(self):
        t = self.now
        self.put(self.history, self.local)
        self.put(self.root / "WTF/Account/Other/SavedVariables/ZuberHelper.lua", f'''ZuberHelperHistory = {{
            "FH|{t+1}|X|Local Mage|", "FH|{t+1}|X|Good Mage|", "FA|{t}|Z|Local Mage|Stormwind"
        }}''')
        self.put(self.tmp / "list.json", json.dumps(self.feed))
        r = self.sync()
        self.assertEqual((r["Local"], r["Imported"]), (1, 0))
        self.assertIn("FA|", self.data.read_text(encoding="utf8"))


if __name__ == "__main__":
    unittest.main()
