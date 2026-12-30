#if (UNITY_IOS || UNITY_ANDROID) && !UNITY_EDITOR
using System;
using System.IO;
using UnityEngine;

// Newly authored. Generates the Daily Patrol and Daily Expedition routes for each UTC day. The Laya model has only
// twelve possible inputs and the app ships their scores (launcher/shell/daily), so sampling needs neither an inference
// library nor a download. The server reads the routes from Server/logs and uses its bundled ones when they are missing.
public static class TftfDailyRoutes
{
    static float[] ReadScores(Stream input)
    {
        var values = new float[12 * 3];
        using (var reader = new BinaryReader(input))
        {
            for (int i = 0; i < values.Length; i++)
            {
                float score = reader.ReadSingle();
                if (float.IsNaN(score) || float.IsInfinity(score)) throw new InvalidDataException("Invalid score");
                values[i] = score;
            }
            if (input.ReadByte() != -1) throw new InvalidDataException("Unexpected score data");
        }
        return values;
    }

    // java.util.Random.nextDouble: the same routes as launcher 1.3 on iOS and the old Android add-on for a UTC day.
    sealed class DayRandom
    {
        const long Multiplier = 0x5DEECE66DL, Mask = (1L << 48) - 1;
        long seed;
        public DayRandom(long day) { seed = (day ^ Multiplier) & Mask; }
        long Next(int bits)
        {
            seed = unchecked(seed * Multiplier + 11) & Mask;
            return seed >> (48 - bits);
        }
        public double Sample() { return ((Next(26) << 27) + Next(27)) / (double)(1L << 53); }
    }

    static string Route(float[] scores, int index, DayRandom random, string previous, int prefix)
    {
        int offset = 3 * index;
        double max = Math.Max(scores[offset], Math.Max(scores[offset + 1], scores[offset + 2]));
        double left = Math.Exp(scores[offset] - max), center = Math.Exp(scores[offset + 1] - max);
        double right = Math.Exp(scores[offset + 2] - max);
        var path = new char[11];
        path[0] = '5';
        int col = 5;
        for (int i = 1; i < path.Length; i++)
        {
            double a = col == 1 ? 0 : left, b = col == 9 ? 0 : right;
            double value = random.Sample() * (a + center + b);
            col += value < a ? -1 : value < a + center || col == 9 ? 0 : 1;
            path[i] = (char)('0' + col);
        }
        if (previous.StartsWith(new string(path, 0, prefix), StringComparison.Ordinal))
        {
            for (int i = 0; i < path.Length; i++) path[i] = (char)('0' + 10 - (path[i] - '0'));
            if (previous.StartsWith(new string(path, 0, prefix), StringComparison.Ordinal)) path[1] = '4';
        }
        return new string(path);
    }

    static void Generate(string dir, float[] scores, long day)
    {
        string target = Path.Combine(dir, "daily-" + day);
        if (File.Exists(target)) return;
        string yesterday = Path.Combine(dir, "daily-" + (day - 1));
        string[] previous = File.Exists(yesterday) ? File.ReadAllLines(yesterday) : new string[0];
        var random = new DayRandom(day);
        string routes = "";
        for (int mode = 0; mode < 2; mode++)
            routes += Route(scores, (int)((day + mode * 5) % 12), random,
                            previous.Length > mode ? previous[mode] : "", mode == 0 ? 7 : 11) + "\n";
        File.WriteAllText(target + ".tmp", routes);
        File.Move(target + ".tmp", target);
    }

    /// <summary>Writes today's and tomorrow's routes to dir, then keeps preparing the next day while the app is open.</summary>
    public static void Start(string dir, byte[] scoreData)
    {
        try
        {
            var scores = ReadScores(new MemoryStream(scoreData));
            Directory.CreateDirectory(dir);
            // Prepare tomorrow before midnight, including when the system suspends the app.
            Action prepare = () =>
            {
                long day = DateTimeOffset.UtcNow.ToUnixTimeSeconds() / 86400;
                Generate(dir, scores, day);
                Generate(dir, scores, day + 1);
            };
            prepare();
            new System.Threading.Thread(() =>
            {
                while (true)
                {
                    System.Threading.Thread.Sleep(60000);
                    try { prepare(); }
                    catch (Exception e) { Debug.LogWarning("[TFTF] daily routes: " + e.Message); }
                }
            }) { IsBackground = true, Name = "DailyRoutes" }.Start();
        }
        catch (Exception e) { Debug.LogWarning("[TFTF] daily routes, using the bundled ones: " + e.Message); }
    }
}
#endif
