using System;
using System.Collections.Generic;
using System.Globalization;
using System.IO;
using System.Linq;
using System.Text;
using System.Text.RegularExpressions;
using System.Web.Script.Serialization;
using Table = System.Collections.Generic.Dictionary<string, object>;

namespace ZuberHelper
{
    internal sealed class Report
    {
        public int Local, Imported, Drivers, Routes, Servers, Recent;
        public int ListDrivers = -1, Riders, Clickers;
        public string Note;
        public bool Installed, Changed;
    }

    internal sealed class Sync
    {
        public static readonly string[] Realms = { "EU-PvE", "EU-PvP", "EU-RP", "EU-RPPvP", "EU-HC",
                                                  "US-PvE", "US-PvP", "US-RP", "US-RPPvP", "US-HC" };
        static readonly string[] Roads = { "Ride","Lift","Road","Trip","Fare","Route","Wheel","Lane","Mile","Path","Hop","Way" };
        static readonly UTF8Encoding Utf8 = new UTF8Encoding(false, true);
        static readonly CultureInfo Inv = CultureInfo.InvariantCulture;
        const string Stamp = "-- Zuber Helper 1.0 | local, generated data\n";
        const string Toc = "## Interface: 16001\n## Title: Zuber Helper\n## Notes: Local discovery hints for Zuber.\n" +
                           "## Version: 1.0.0\n## SavedVariables: ZuberHelperHistory\n\nData.lua\n";
        const int Day = 86400, ListLimit = 2000;
        internal static Func<string,string> Fetch = Feed.Get;
        readonly long now = DateTimeOffset.UtcNow.ToUnixTimeSeconds();
        readonly Dictionary<string,Hint> drivers = new Dictionary<string,Hint>(StringComparer.OrdinalIgnoreCase);
        readonly Dictionary<string,long> closed = new Dictionary<string,long>(StringComparer.OrdinalIgnoreCase);
        readonly Dictionary<string,Hint> routes = new Dictionary<string,Hint>();
        readonly SortedDictionary<int,string> servers = new SortedDictionary<int,string>();
        readonly Report report = new Report();
        readonly HashSet<string> members = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
        long serverTime, listTime;
        int skipped;
        string selected;

        sealed class Hint
        {
            public string Scope, Kind, Name, Place;
            public long Seen;
            public bool Imported { get { return Kind == "I" || Kind == "P"; } }
            public string Line()
            {
                return Scope + "|" + Seen.ToString(Inv) + "|" + Kind + "|" + Name + (Place == null ? "" : "|" + Place);
            }
        }

        public static string DefaultRoot()
        {
            var baseDir = Environment.GetFolderPath(Environment.SpecialFolder.ProgramFilesX86);
            return Path.Combine(baseDir, "World of Warcraft", "_forever_");
        }

        static string World(string realm)
        {
            int index = Array.IndexOf(Realms, realm);
            return index < 0 ? null : ((char)('A' + index)).ToString();
        }

        static object Field(Table t, string key)
        {
            object value;
            return t != null && t.TryGetValue(key, out value) ? value : null;
        }

        static long Num(object value)
        {
            if (value is int) return (int)value;
            return value is long ? (long)value : -1;
        }

        static long Digits(string value)
        {
            long n;
            return value.Length <= 10 && Int64.TryParse(value, NumberStyles.None, Inv, out n) ? n : -1;
        }

        bool Fresh(long when, int age)
        {
            return when >= now - age && when <= now + 300;
        }

        static bool Link(string path)
        {
            return (File.GetAttributes(path) & FileAttributes.ReparsePoint) != 0;
        }

        static void CheckFolder(string path)
        {
            if (!Directory.Exists(path) || Link(path))
                throw new IOException("Choose a local WoW Forever folder with an Interface and AddOns folder.");
        }

        static string ReadFile(string file)
        {
            if (Link(file)) throw new IOException("Linked helper files are not supported.");
            using (var input = new FileStream(file, FileMode.Open, FileAccess.Read, FileShare.Read | FileShare.Delete))
            {
                if (input.Length > 4 * 1024 * 1024) throw new InvalidDataException("Oversized data file.");
                var bytes = new byte[(int)input.Length];
                int offset = 0;
                while (offset < bytes.Length)
                {
                    int n = input.Read(bytes, offset, bytes.Length-offset);
                    if (n == 0) throw new EndOfStreamException();
                    offset += n;
                }
                return Utf8.GetString(bytes);
            }
        }

        Table LocalFile(string path, string variable)
        {
            if (!File.Exists(path)) return null;
            try { return Reader.Parse(ReadFile(path), variable); }
            catch (Exception e) { if (!InputError(e)) throw; skipped++; return null; }
        }

        // Never deserialize arbitrary Lua as code. Only strings matching the
        // schema survive, and the generated Lua encoder quotes them again.
        static bool NameOK(string name)
        {
            return name != null && name.Length <= 40 && Utf8.GetByteCount(name) <= 40 &&
                Regex.IsMatch(name, @"\A\p{L}[\p{L}'-]* \p{L}[\p{L}'-]*\z");
        }

        // Directory membership and the last time a driver was seen open are
        // independent. Zero means unknown. Never invent a sighting on sync.
        void Member(string name, string role, long seen, long place)
        {
            if (seen < 0 || seen > now+300 || place < 0 || place > Int32.MaxValue ||
                (role!="d" && role!="r" && role!="c") || !NameOK(name)) return;
            if (members.Add(name))
            {
                if (role=="r") report.Riders++;
                else if (role=="c") report.Clickers++;
                else report.ListDrivers++;
            }
            else if (role!="d" || !drivers.ContainsKey(selected+"|"+name)) return;
            if (role=="d") Driver(selected,seen,"I",name,"");
        }

        void Driver(string scope, long seen, string kind, string name, string place)
        {
            if (!NameOK(name) || (kind=="I" ? seen<0 || seen>now+300 : !Fresh(seen, 2*Day))) return;
            if (place == null || place.Length > 60 || Utf8.GetByteCount(place) > 60 ||
                !Regex.IsMatch(place, @"\A[\p{L}0-9 '.(),:-]*\z")) place = "";
            var key = scope + "|" + name;
            Hint old;
            // Keep locally observed transport and destination when merging.
            if (drivers.TryGetValue(key,out old) && ((!old.Imported && kind=="I") || old.Seen>=seen)) return;
            drivers[key] = new Hint { Scope=scope, Seen=seen, Kind=kind, Name=name, Place=place };
        }

        void Route(string scope, long seen, string kind, long index)
        {
            if (!Fresh(seen,Day) || index < 1 || index > (kind=="N" ? 8 : 400)) return;
            string key = scope + (kind=="N" ? "N" : "R");
            Hint old;
            if (routes.TryGetValue(key,out old) && old.Seen>=seen) return;
            routes[key] = new Hint {Scope=scope, Seen=seen, Kind=kind, Name=index.ToString(Inv)};
        }

        void SharedRoute(Table route)
        {
            var live = Field(route,"live") as string;
            if (live==null || live.Length>16) return;
            for (int i=0;i<Roads.Length;i++)
            {
                string prefix = "Wuber"+Roads[i]+selected[1];
                if (!live.StartsWith(prefix,StringComparison.Ordinal)) continue;
                var suffix = live.Substring(prefix.Length);
                long round = suffix=="" ? 1 : Digits(suffix);
                if (suffix!="" && (round<2 || suffix[0]=='0')) return;
                Route(selected,Num(Field(route,"made")),"P",1+i+(round-1)*Roads.Length);
                return;
            }
        }

        void Rows(Table t, bool imported)
        {
            if (t==null) return;
            foreach (object raw in t.Values)
            {
                var line=raw as string;
                if (line==null || line.Length>140) continue;
                var p=line.Split('|');
                if (p.Length<4 || !Regex.IsMatch(p[0],@"\A[A-J][AH]\z") || (imported && p[0]!=selected)) continue;
                if (p.Length==5 && (imported ? p[2]=="I" : p[2]=="Z" || p[2]=="S"))
                    Driver(p[0],Digits(p[1]),p[2],p[3],p[4]);
                if (!imported && p.Length==5 && p[2]=="X" && Fresh(Digits(p[1]),2*Day))
                {
                    var id=p[0]+"|"+p[3];
                    long stamp;
                    if (!closed.TryGetValue(id,out stamp) || stamp<Digits(p[1])) closed[id]=Digits(p[1]);
                }
                if (p.Length==4 && (imported ? p[2]=="P" : p[2]=="R" || p[2]=="N"))
                    Route(p[0],Digits(p[1]),p[2],Digits(p[3]));
            }
        }

        void History(string root)
        {
            string wtf=Path.Combine(root,"WTF"), accounts=Path.Combine(wtf,"Account");
            if (!Directory.Exists(accounts) || Link(wtf) || Link(accounts)) return;
            foreach (string folder in Directory.EnumerateDirectories(accounts).Take(64))
            {
                string saved=Path.Combine(folder,"SavedVariables");
                if (Link(folder) || !Directory.Exists(saved) || Link(saved)) continue;
                Rows(LocalFile(Path.Combine(saved,"ZuberHelper.lua"),"ZuberHelperHistory"),false);
            }
        }

        // Keep only validated mappings for the player's numeric server lookup.
        void Maps(Table table,long made,bool cached)
        {
            if (table==null || !Fresh(made,7*Day) || made<=serverTime) return;
            foreach (var pair in table)
            {
                long id=Digits(pair.Key);
                var world=pair.Value as string;
                if (!cached) world=World(world);
                if (id>=1 && id<=9999999 && world!=null && Regex.IsMatch(world,@"\A[A-J]\z"))
                    servers[(int)id]=world;
                if (servers.Count>=512) break;
            }
            if (servers.Count>0) serverTime=made;
        }

        Table Request(string path)
        {
            try
            {
                var serializer=new JavaScriptSerializer { MaxJsonLength=1024*1024, RecursionLimit=12 };
                string json=Fetch(path);
                if (String.IsNullOrEmpty(json) || json.IndexOf("__type",StringComparison.Ordinal)>=0) return null;
                var result=serializer.DeserializeObject(json) as Table;
                if (Num(Field(result,"v"))==1) return result;
            }
            catch (Exception e) { if (!InputError(e) && !(e is InvalidOperationException)) throw; }
            return null;
        }

        bool PublicList(string realm,string faction)
        {
            var data=Request("list/"+realm+"/"+faction+".json");
            var rows=Field(data,"names") as object[];
            long made=Num(Field(data,"made"));
            if (rows==null || !Fresh(made,Day) || Field(data,"realm") as string!=realm ||
                Field(data,"faction") as string!=faction) return false;
            listTime=made;
            report.ListDrivers=0;
            foreach (var item in rows.Take(ListLimit))
            {
                var row=item as object[];
                if (row!=null && row.Length>=4) Member(row[0] as string,row[1] as string,Num(row[2]),Num(row[3]));
            }
            if (rows.Length>0 && members.Count==0) { listTime=0; report.ListDrivers=-1; return false; }
            SharedRoute(Field(data,"channels") as Table);
            return true;
        }

        bool Fallback(string addons,string realm,string faction,Table prior)
        {
            string folder=Path.Combine(addons,"WuberHelper");
            var other=Directory.Exists(folder) && !Link(folder) ?
                LocalFile(Path.Combine(folder,"Data.lua"),"WuberHelperData") : null;
            var list=Field(Field(other,realm) as Table,faction) as Table;
            long when=Num(Field(other,"made"));
            long past=Field(prior,"scope") as string==selected ? Num(Field(prior,"made")) : -1;
            var totals=Field(prior,"totals") as Table;
            long d=Num(Field(totals,"drivers")), r=Num(Field(totals,"riders")), c=Num(Field(totals,"clickers"));
            bool counted=d>=0 && r>=0 && c>=0 && d<=ListLimit && r<=ListLimit && c<=ListLimit && d+r+c<=ListLimit;
            // A 1.0.0 snapshot discarded older names. Prefer a complete
            // directory of the same age while upgrading its local preview.
            if (Fresh(past,Day) && (past>when || (past==when && counted) || list==null || !Fresh(when,Day)))
            {
                listTime=past;
                if (counted) { report.ListDrivers=(int)d; report.Riders=(int)r; report.Clickers=(int)c; }
                Rows(Field(prior,"drivers") as Table,true);
                Rows(Field(prior,"routes") as Table,true);
                return true;
            }
            if (Num(Field(other,"v"))!=1 || list==null || !Fresh(when,Day)) return false;
            listTime=when;
            report.ListDrivers=0;
            foreach (var value in list.Values.Take(ListLimit))
            {
                var p=(value as string ?? "").Split('|');
                if (p.Length==4) Member(p[0],p[1],Digits(p[2]),Digits(p[3]));
            }
            SharedRoute(Field(Field(Field(other,"channels") as Table,realm) as Table,faction) as Table);
            Maps(Field(other,"servers") as Table,when,false);
            return true;
        }

        static bool InputError(Exception e)
        {
            return e is IOException || e is InvalidDataException || e is FormatException || e is ArgumentException ||
                   e is UnauthorizedAccessException || e is OverflowException || e is System.Net.WebException;
        }

        static string Quote(string value)
        {
            return "\"" + value.Replace("\\","\\\\").Replace("\"","\\\"") + "\"";
        }

        string Export()
        {
            var s=new StringBuilder(Stamp);
            s.AppendFormat(Inv,"ZuberHelperData = {{v=1, scope={0}, made={1}, serverTime={2},\n",Quote(selected),listTime,serverTime);
            if (report.ListDrivers>=0)
                s.AppendFormat(Inv,"totals={{drivers={0},riders={1},clickers={2}}},\n",report.ListDrivers,report.Riders,report.Clickers);
            s.Append("servers={\n");
            foreach (var kv in servers) s.AppendFormat(Inv,"[{0}]={1},\n",kv.Key,Quote(kv.Value));
            s.Append("},\nroutes={\n");
            foreach (var item in routes.Values.OrderBy(x=>x.Scope+x.Kind,StringComparer.Ordinal))
                s.Append(Quote(item.Line())).Append(",\n");
            s.Append("},\ndrivers={\n");
            // The public side gets its full capacity. The independent local
            // history has its own budget and cannot crowd out public names.
            var eligible=drivers.Where(x=>!closed.ContainsKey(x.Key) || closed[x.Key]<x.Value.Seen)
                     .Select(x=>x.Value).OrderByDescending(x=>x.Seen).ThenBy(x=>x.Name,StringComparer.Ordinal).ToList();
            foreach (var item in eligible.Where(x=>x.Imported).Take(ListLimit)
                     .Concat(eligible.Where(x=>!x.Imported).Take(1024)))
            {
                s.Append(Quote(item.Line())).Append(",\n");
                if (Fresh(item.Seen,2*Day)) report.Recent++;
                if (item.Imported) report.Imported++; else report.Local++;
            }
            report.Drivers=report.Local+report.Imported;
            report.Routes=routes.Count;
            report.Servers=servers.Count;
            return s.Append("}}\n").ToString();
        }

        static bool Save(string path,string content)
        {
            bool exists=File.Exists(path);
            if (exists)
            {
                string current=ReadFile(path);
                if (current==content) return false;
                if (!current.StartsWith(Stamp,StringComparison.Ordinal))
                    throw new IOException("Unrecognized ZuberHelper file. Keep a backup and choose a clean installation.");
            }
            string temp=path+"."+Guid.NewGuid().ToString("N")+".tmp";
            try
            {
                using (var output=new FileStream(temp,FileMode.CreateNew,FileAccess.Write,FileShare.None))
                {
                    var bytes=Utf8.GetBytes(content);
                    output.Write(bytes,0,bytes.Length);
                    output.Flush(true);
                }
                if (exists) File.Replace(temp,path,null);
                else File.Move(temp,path);
            }
            finally { if (File.Exists(temp)) File.Delete(temp); }
            return true;
        }

        internal static Report Run(string root,bool shared,bool write,string realm,string faction)
        {
            if (String.IsNullOrWhiteSpace(root) || !Path.IsPathRooted(root) || Path.GetFullPath(root).StartsWith(@"\\",StringComparison.Ordinal))
                throw new IOException("Select your local _forever_ folder.");
            if (World(realm)==null || (faction!="H" && faction!="A"))
                throw new ArgumentException("Select a realm and faction.");
            var index=new Sync {selected=shared ? World(realm)+faction : ""};
            return index.Build(Path.GetFullPath(root),realm,faction,shared,write);
        }

        Report Build(string root,string realm,string faction,bool shared,bool write)
        {
            string ui=Path.Combine(root,"Interface"), addons=Path.Combine(ui,"AddOns");
            CheckFolder(root); CheckFolder(ui); CheckFolder(addons);
            var addon=Path.Combine(addons,"Zuber");
            if (!Directory.Exists(addon) || Link(addon) || !File.Exists(Path.Combine(addon,"Zuber.toc")))
                throw new IOException("Install Zuber 3.2 or later in this WoW Forever folder first.");
            string version=ReadFile(Path.Combine(addon,"Zuber.toc"));
            var match=Regex.Match(version,@"(?m)^## Version:\s*(\d+\.\d+\.\d+)\s*$");
            Version ver;
            if (!Version.TryParse(match.Groups[1].Value,out ver) || ver<new Version(3,2,0))
                throw new IOException("Update Zuber to 3.2 or later before syncing.");
            var dir=Path.Combine(addons,"ZuberHelper");
            string toc=Path.Combine(dir,"ZuberHelper.toc"), data=Path.Combine(dir,"Data.lua");
            if (Directory.Exists(dir))
            {
                CheckFolder(dir);
                if ((File.Exists(toc) && ReadFile(toc)!=Toc) || (File.Exists(data) && !ReadFile(data).StartsWith(Stamp,StringComparison.Ordinal)))
                    throw new IOException("The existing ZuberHelper folder contains an unrecognized file.");
            }
            report.Installed=File.Exists(toc) && File.Exists(data);
            History(root);
            report.Note=shared ? "Sync to fetch the selected public directory." : "Local mode. Only Zuber observations are used.";
            if (shared)
            {
                var prior=LocalFile(data,"ZuberHelperData");
                var online=write && PublicList(realm,faction);
                if (online)
                {
                    report.Note="Public directory refreshed. Only live replies appear on Ride.";
                    var maps=Request("servers");
                    Maps(Field(maps,"servers") as Table,Num(Field(maps,"made")),false);
                }
                else
                {
                    bool cache=Fallback(addons,realm,faction,prior);
                    if (write) report.Note=cache ? "Public list unavailable. Using recent cached hints." :
                                                   "Public list unavailable. Local Zuber discovery still works.";
                }
                if (servers.Count==0) Maps(Field(prior,"servers") as Table,Num(Field(prior,"serverTime")),true);
            }
            string output=Export();
            if (skipped>0) report.Note+=" Unreadable data skipped.";
            if (write)
            {
                Directory.CreateDirectory(dir);
                CheckFolder(dir);
                report.Changed=Save(data,output);
                report.Changed=Save(toc,Toc) || report.Changed;
                report.Installed=true;
            }
            return report;
        }
    }
}
