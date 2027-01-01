using System;
using System.Collections.Generic;
using System.Globalization;
using System.Text;

namespace ZuberHelper
{
    // Only the literal subset used by local data files. No Lua runtime,
    // symbol resolution or recovery from a partially written table.
    internal static class Reader
    {
        private static readonly UTF8Encoding Utf8 = new UTF8Encoding(false, true);

        private static FormatException Invalid()
        {
            return new FormatException("Invalid or unsupported helper data.");
        }

        public static Dictionary<string, object> Parse(string text, string expectedGlobal)
        {
            if ((expectedGlobal != "ZuberHelperHistory" && expectedGlobal != "WuberHelperData" && expectedGlobal != "ZuberHelperData") ||
                String.IsNullOrEmpty(text) || text.Length > 4 * 1024 * 1024 || text.IndexOf('\0') >= 0)
                throw Invalid();
            try
            {
                return new Parser(Utf8.GetBytes(text)).Read(expectedGlobal);
            }
            catch (EncoderFallbackException) { throw Invalid(); }
            catch (DecoderFallbackException) { throw Invalid(); }
        }

        private sealed class Parser
        {
            private readonly byte[] data;
            // Lua decimal escapes encode bytes. Decode the completed UTF-8 string once.
            private readonly byte[] buffer = new byte[1024];
            private int pos, entries;

            internal Parser(byte[] input)
            {
                data = input;
                if (data.Length >= 3 && data[0] == 0xef && data[1] == 0xbb && data[2] == 0xbf) pos = 3;
            }

            private char Current { get { return pos < data.Length ? (char)data[pos] : '\0'; } }
            private static bool Digit(char c) { return c >= '0' && c <= '9'; }
            private static bool Letter(char c)
            {
                return c == '_' || (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z');
            }

            private void Skip()
            {
                while (true)
                {
                    while (Current == ' ' || (Current >= '\t' && Current <= '\r')) ++pos;
                    if (Current != '-' || pos + 1 == data.Length || data[pos + 1] != '-') return;
                    pos += 2;
                    // Long comments have different boundaries from line comments.
                    if (Current == '[' && pos + 1 < data.Length &&
                        (data[pos + 1] == '[' || data[pos + 1] == '=')) throw Invalid();
                    while (Current != '\0' && Current != '\r' && Current != '\n') ++pos;
                }
            }

            private bool Take(char c)
            {
                Skip();
                if (Current != c) return false;
                ++pos;
                return true;
            }

            private void Expect(char c)
            {
                if (!Take(c)) throw Invalid();
            }

            internal Dictionary<string, object> Read(string global)
            {
                Skip();
                if (Name() != global) throw Invalid();
                Expect('=');
                var result = Table(1);
                Take(';');
                Skip();
                if (pos != data.Length) throw Invalid();
                return result;
            }

            private string Name()
            {
                if (!Letter(Current)) throw Invalid();
                int start = pos++;
                while (Letter(Current) || Digit(Current)) ++pos;
                if (pos - start > 128) throw Invalid();
                string name = Encoding.ASCII.GetString(data, start, pos - start);
                switch (name)
                {
                    case "and": case "break": case "do": case "else": case "elseif": case "end":
                    case "for": case "function": case "if": case "in": case "local": case "nil":
                    case "not": case "or": case "repeat": case "return": case "then": case "until":
                    case "while": throw Invalid();
                    default: return name;
                }
            }

            private long Integer()
            {
                int start = pos;
                if (Current == '-') ++pos;
                if (!Digit(Current)) throw Invalid();
                while (Digit(Current)) ++pos;
                long n;
                if (pos - start > 20 || !Int64.TryParse(Encoding.ASCII.GetString(data, start, pos - start),
                    NumberStyles.AllowLeadingSign, CultureInfo.InvariantCulture, out n)) throw Invalid();
                return n;
            }

            private byte Escape()
            {
                char c = Current;
                ++pos;
                switch (c)
                {
                    case '\'': case '"': case '\\': return (byte)c;
                    case 'a': return 7;
                    case 'b': return 8;
                    case 'f': return 12;
                    case 'n': return 10;
                    case 'r': return 13;
                    case 't': return 9;
                    case 'v': return 11;
                    case '\r': case '\n':
                        if (Current == (c == '\r' ? '\n' : '\r')) ++pos;
                        return 10;
                    default:
                        if (!Digit(c)) throw Invalid();
                        int n = c - '0';
                        for (int i = 0; i < 2 && Digit(Current); ++i, ++pos) n = n * 10 + (Current - '0');
                        if (n == 0 || n > 255) throw Invalid();
                        return (byte)n;
                }
            }

            private string Quoted()
            {
                char quote = Current;
                ++pos;
                int size = 0;
                while (Current != quote)
                {
                    if (Current == '\0' || Current == '\r' || Current == '\n' || size == buffer.Length)
                        throw Invalid();
                    byte b = data[pos++];
                    buffer[size++] = b == '\\' ? Escape() : b;
                }
                ++pos;
                return Utf8.GetString(buffer, 0, size);
            }

            private object Value(int depth)
            {
                Skip();
                if (Current == '{') return Table(depth + 1);
                if (Current == '"' || Current == '\'') return Quoted();
                if (!Letter(Current)) return Integer();
                string name = Name();
                if (name == "true" || name == "false") return name == "true";
                throw Invalid();
            }

            private Dictionary<string, object> Table(int depth)
            {
                if (depth > 12) throw Invalid();
                Expect('{');
                var result = new Dictionary<string, object>(StringComparer.Ordinal);
                int index = 0;
                while (!Take('}'))
                {
                    if (++entries > 50000) throw Invalid();
                    string key = null;
                    object value;
                    if (Take('['))
                    {
                        Skip();
                        key = Current == '"' || Current == '\'' ? Quoted() :
                            Integer().ToString(CultureInfo.InvariantCulture);
                        Expect(']');
                        Expect('=');
                        value = Value(depth);
                    }
                    else if (Letter(Current))
                    {
                        string name = Name();
                        if (name == "true" || name == "false") value = name == "true";
                        else
                        {
                            key = name;
                            Expect('=');
                            value = Value(depth);
                        }
                    }
                    else value = Value(depth);
                    if (key == null) key = (++index).ToString(CultureInfo.InvariantCulture);
                    if (result.ContainsKey(key)) throw Invalid();
                    result.Add(key, value);
                    if (!Take(',') && !Take(';'))
                    {
                        Expect('}');
                        break;
                    }
                }
                return result;
            }
        }
    }
}
