using System;
using System.IO;
using System.Net;
using System.Text;
using System.Diagnostics;

namespace ZuberHelper
{
    // Two public GET resources. No account identifiers, local names, headers
    // from another client, redirects, uploads, installers or code downloads.
    internal static class Feed
    {
        const int Limit = 1024 * 1024;
        internal static string Get(string path)
        {
            var request = (HttpWebRequest)WebRequest.Create("https://helper.wuber.io/v1/" + path);
            request.AllowAutoRedirect = false;
            request.UserAgent = "ZuberHelper/1.0.1 (read-only directory)";
            request.Accept = "application/json";
            request.Timeout = request.ReadWriteTimeout = 8000;
            request.AutomaticDecompression = DecompressionMethods.GZip | DecompressionMethods.Deflate;
            var timer = Stopwatch.StartNew();
            try
            {
                using (var response = (HttpWebResponse)request.GetResponse())
                {
                    if (response.StatusCode != HttpStatusCode.OK || response.ContentLength > Limit ||
                        !String.Equals(response.ContentType.Split(';')[0].Trim(), "application/json", StringComparison.OrdinalIgnoreCase))
                        throw new InvalidDataException("Unexpected directory response.");
                    using (var stream = response.GetResponseStream())
                    using (var buffer = new MemoryStream())
                    {
                        var chunk = new byte[8192];
                        int n;
                        while ((n = stream.Read(chunk, 0, chunk.Length)) != 0)
                        {
                            if (timer.ElapsedMilliseconds > 12000 || buffer.Length + n > Limit)
                                throw new InvalidDataException("Directory response exceeded limits.");
                            buffer.Write(chunk, 0, n);
                        }
                        return new UTF8Encoding(false, true).GetString(buffer.ToArray());
                    }
                }
            }
            catch (WebException ex)
            {
                if (ex.Response != null) ex.Response.Close();
                throw new IOException("Directory is unavailable.", ex);
            }
        }
    }
}
