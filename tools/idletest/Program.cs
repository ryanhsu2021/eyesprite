using System;
using System.Threading;
using EyeGuardian.Models;
using EyeGuardian.Services;

namespace IdleTest
{
    /// <summary>可编程的空闲信号源，模拟「离开/回来」并记录引擎传下来的阈值。</summary>
    sealed class FakeIdle : IIdleSource
    {
        public bool Away;
        public TimeSpan Span;
        public int LastThreshold = -1;
        public int Calls;

        public bool IsAway(int thresholdSeconds, out IdleProbe probe)
        {
            Calls++;
            LastThreshold = thresholdSeconds;
            probe = new IdleProbe { IdleSpan = Span };
            return Away;
        }
    }

    static class Program
    {
        static int _fail;

        static void Check(string name, bool ok, string detail = "")
        {
            Console.WriteLine($"  [{(ok ? "PASS" : "FAIL")}] {name}{(detail.Length > 0 ? "  -> " + detail : "")}");
            if (!ok) _fail++;
        }

        static AppSettings Base()
        {
            return new AppSettings
            {
                ShortGapMinutes = 30,
                ShortDurationMinutes = 1,
                LongGapMinutes = 60,
                LongDurationMinutes = 5,
                IdleDetection = true,
                IdleThresholdSeconds = 120,
                AwayResetMinutes = 5
            };
        }

        /// <summary>累计运行 seconds 秒（引擎按真实 delta 累计离开时长，只能如实等待）。</summary>
        static void Run(GuardEngine e, int seconds, Action<int> perSecond = null)
        {
            for (int i = 0; i < seconds; i++)
            {
                Thread.Sleep(1000);
                e.Tick();
                perSecond?.Invoke(i + 1);
            }
        }

        static void Main(string[] args)
        {
            if (args.Length > 0 && args[0] == "alert") { AlertTests(); return; }
            if (args.Length > 0 && args[0] == "audio") { AudioTests(); return; }
            IdleTests();
        }

        // ================= 长休息前提醒 =================

        static readonly System.Reflection.BindingFlags Priv =
            System.Reflection.BindingFlags.NonPublic | System.Reflection.BindingFlags.Instance;

        static void SetField(GuardEngine e, string name, object value)
            => typeof(GuardEngine).GetField(name, Priv).SetValue(e, value);

        /// <summary>
        /// 长休间隔下限是 5 分钟（AppSettings.LongGap 里有 Math.Max(5, ...) 兜底），
        /// 所以先用反射把「长休到点时刻」精确摆到指定位置验证 60 秒窗口，再做一次真实计时。
        /// </summary>
        static void AlertTests()
        {
            Console.WriteLine("=== A. 提醒窗口边界（精确摆放长休到点时刻） ===");
            var s = Base();
            s.IdleDetection = false;
            s.AlertBeforeLongBreak = true;
            var e = new GuardEngine(s, new FakeIdle());
            int fired = 0;
            e.LongBreakSoon += () => fired++;
            e.Start();
            e.Tick();

            SetField(e, "_longDue", DateTime.Now.AddSeconds(70));
            SetField(e, "_alertedLong", false);
            Run(e, 2);
            Check("长休还有 70 秒 -> 不提醒", fired == 0, $"{fired} 次");

            SetField(e, "_longDue", DateTime.Now.AddSeconds(58));
            SetField(e, "_alertedLong", false);
            Run(e, 4);
            Check("进入 60 秒窗口 -> 提醒 1 次", fired == 1, $"{fired} 次");
            Check("提醒不会每秒重复", fired == 1, $"{fired} 次");

            Console.WriteLine();
            Console.WriteLine("=== B. 总开关（实时生效，无需重启） ===");
            SetField(e, "_alertedLong", false);
            SetField(e, "_longDue", DateTime.Now.AddSeconds(45));
            s.AlertBeforeLongBreak = false;
            Run(e, 2);
            Check("关闭开关后，40 秒处不再提醒", fired == 1, $"仍为 {fired} 次");

            SetField(e, "_alertedLong", false);
            s.AlertBeforeLongBreak = true;
            Run(e, 2);
            Check("重新打开开关，同一位置立刻恢复提醒", fired == 2, $"{fired} 次");

            Console.WriteLine();
            Console.WriteLine("=== C. 真实计时（长休 5 分钟，不做任何时间干预） ===");
            var s2 = Base();
            s2.IdleDetection = false;
            s2.AlertBeforeLongBreak = true;
            s2.ShortGapMinutes = 30;
            s2.LongGapMinutes = 5;
            var e2 = new GuardEngine(s2, new FakeIdle());
            int at = -1, cnt = 0;
            e2.LongBreakSoon += () => { cnt++; if (at < 0) at = _elapsed; };
            e2.Start();
            for (int i = 1; i <= 245; i++)
            {
                Thread.Sleep(1000);
                _elapsed = i;
                e2.Tick();
            }
            Check("第 240 秒（长休前 60 秒）触发", at >= 238 && at <= 243, $"实际第 {at} 秒");
            Check("全程只提醒一次", cnt == 1, $"{cnt} 次");
            Check("提醒后尚未进入休息（说明是「提前提醒」不是「开始休息」）",
                !e2.InBreak && e2.Snapshot().ToLong.TotalSeconds > 0,
                $"距长休还剩 {e2.Snapshot().ToLong.TotalSeconds:F0}s");

            Console.WriteLine();
            Console.WriteLine(_fail == 0 ? "结果：全部通过" : $"结果：{_fail} 项失败");
            Environment.Exit(_fail == 0 ? 0 : 1);
        }

        static int _elapsed;

        // ================= 休息提示音 =================

        static void AudioTests()
        {
            Console.WriteLine("=== 休息提示音（Asterisk）是否真的能出声 ===");
            var idle = Audio.Sample(1200);
            Console.WriteLine($"  静置基线：峰值 min={idle.min:F5} max={idle.max:F5} avg={idle.avg:F5}");

            double peak;
            var t = new Thread(() =>
            {
                for (int i = 0; i < 3; i++) { Audio.PlayAsterisk(); Thread.Sleep(180); }
            });
            t.Start();
            peak = Audio.PeakDuring(1600);
            t.Join();
            Console.WriteLine($"  播放提示音期间：峰值 max={peak:F5}");

            bool audible = peak > Math.Max(0.01, idle.avg * 3);
            Check("播放 Asterisk 时默认播放设备有电平输出", audible,
                audible ? $"峰值 {peak:F5}（基线 {idle.avg:F5}）"
                        : $"峰值仅 {peak:F5}，与基线 {idle.avg:F5} 无差别 -> 系统可能被静音/无声方案");

            Console.WriteLine();
            Console.WriteLine(_fail == 0 ? "结果：全部通过" : $"结果：{_fail} 项失败");
            Environment.Exit(_fail == 0 ? 0 : 1);
        }

        static void IdleTests()
        {
            Console.WriteLine("=== 1. 阈值参数（多久没输入算离开）是否真的传给探测器 ===");
            var s = Base();
            var fake = new FakeIdle();
            var e = new GuardEngine(s, fake);
            e.Start();
            e.Tick();
            Check("启动后首次探测使用设置值 120s", fake.LastThreshold == 120, $"实测 {fake.LastThreshold}s");

            s.IdleThresholdSeconds = 300;          // 用户在界面上点 + 到 5 分钟
            e.Tick();
            Check("改设置后下一次探测立即变 300s（无需重启）", fake.LastThreshold == 300, $"实测 {fake.LastThreshold}s");

            s.IdleThresholdSeconds = 60;
            e.Tick();
            Check("再改回 60s 同样立即生效", fake.LastThreshold == 60, $"实测 {fake.LastThreshold}s");

            Console.WriteLine();
            Console.WriteLine("=== 2. 判定为离开时，两个倒计时是否停住（不白扣时间） ===");
            s = Base();
            fake = new FakeIdle { Away = false };
            e = new GuardEngine(s, fake);
            e.Start();
            e.Tick();
            var before = e.Snapshot().ToShort.TotalSeconds;
            fake.Away = true;                       // 人走了
            Run(e, 5);
            var after = e.Snapshot().ToShort.TotalSeconds;
            Check("离开 5s 期间，距下次短休不再减少", Math.Abs(after - before) < 0.6,
                $"离开前 {before:F0}s / 离开后 {after:F0}s");
            Check("离开期间快照标记 Idle", e.Snapshot().Idle);

            Console.WriteLine();
            Console.WriteLine("=== 3. 「离开多久算休息过」= 1 分钟，离开 65 秒应结算为一次休息 ===");
            s = Base();
            s.AwayResetMinutes = 1;
            fake = new FakeIdle { Away = false };
            e = new GuardEngine(s, fake);
            e.Start();
            e.Tick();
            TimeSpan? settled = null;
            e.AwaySettled += t => settled = t;
            fake.Away = true;
            Run(e, 65);
            fake.Away = false;                      // 人回来了
            e.Tick();
            Check("离开 65s ≥ 重置阈值 60s -> 触发休息结算", settled != null,
                settled != null ? $"结算时长 {settled.Value.TotalSeconds:F0}s" : "未触发");
            var toShort = e.Snapshot().ToShort;
            Check("结算后短休倒计时重新回到满格（约 30 分钟）", toShort.TotalMinutes > 29.5,
                $"实测 {toShort.TotalMinutes:F1} 分钟");

            Console.WriteLine();
            Console.WriteLine("=== 4. 「离开多久算休息过」= 5 分钟，离开同样 65 秒不应结算（只给宽限） ===");
            s = Base();
            s.AwayResetMinutes = 5;
            fake = new FakeIdle { Away = false };
            e = new GuardEngine(s, fake);
            e.Start();
            e.Tick();
            settled = null;
            e.AwaySettled += t => settled = t;
            var dueBefore = e.Snapshot().ToShort.TotalSeconds;
            fake.Away = true;
            Run(e, 65);
            fake.Away = false;
            e.Tick();
            Check("离开 65s < 重置阈值 300s -> 不结算休息", settled == null,
                settled == null ? "未触发，符合预期" : $"误触发 {settled.Value.TotalSeconds:F0}s");
            var dueAfter = e.Snapshot().ToShort.TotalSeconds;
            Check("倒计时被整体后移（离开的时间被补回）", dueAfter >= dueBefore - 1,
                $"离开前 {dueBefore:F0}s / 回来后 {dueAfter:F0}s");

            Console.WriteLine();
            Console.WriteLine("=== 5. 总开关关闭时，即使探测器报「离开」也不应生效 ===");
            s = Base();
            s.IdleDetection = false;
            fake = new FakeIdle { Away = true, Span = TimeSpan.FromHours(2) };
            e = new GuardEngine(s, fake);
            e.Start();
            Run(e, 3);
            Check("关闭空闲检测 -> IsIdle 恒为 false", !e.Snapshot().Idle);
            Check("关闭空闲检测 -> 根本不调用探测器", fake.Calls == 0, $"调用 {fake.Calls} 次");

            Console.WriteLine();
            Console.WriteLine(_fail == 0 ? "结果：全部通过" : $"结果：{_fail} 项失败");
            Environment.Exit(_fail == 0 ? 0 : 1);
        }
    }
}
