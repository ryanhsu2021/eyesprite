using System;
using System.Diagnostics;
using System.Runtime.InteropServices;
using System.Threading;

namespace IdleTest
{
    /// <summary>直接读默认播放设备的峰值电平，用来判断「机器到底有没有在出声」。</summary>
    static class Audio
    {
        [ComImport, Guid("BCDE0395-E52F-467C-8E3D-C4579291692E")]
        class MMDeviceEnumerator { }

        [ComImport, InterfaceType(ComInterfaceType.InterfaceIsIUnknown),
         Guid("A95664D2-9614-4F35-A746-DE8DB63617E6")]
        interface IMMDeviceEnumerator
        {
            [PreserveSig] int EnumAudioEndpoints(int dataFlow, int stateMask, out IntPtr devices);
            [PreserveSig] int GetDefaultAudioEndpoint(int dataFlow, int role, out IMMDevice device);
        }

        [ComImport, InterfaceType(ComInterfaceType.InterfaceIsIUnknown),
         Guid("D666063F-1587-4E43-81F1-B948E807363F")]
        interface IMMDevice
        {
            [PreserveSig] int Activate(ref Guid iid, int clsCtx, IntPtr activationParams,
                                       [MarshalAs(UnmanagedType.Interface)] out IAudioMeterInformation meter);
        }

        [ComImport, InterfaceType(ComInterfaceType.InterfaceIsIUnknown),
         Guid("C02216F6-8C67-4B5B-9D00-D008E73E0064")]
        interface IAudioMeterInformation
        {
            [PreserveSig] int GetPeakValue(out float peak);
        }

        [DllImport("user32.dll")]
        static extern bool MessageBeep(uint uType);

        /// <summary>采样一段时间，返回 (最小, 最大, 平均) 峰值。</summary>
        public static (double min, double max, double avg) Sample(int milliseconds)
        {
            var enumerator = (IMMDeviceEnumerator)new MMDeviceEnumerator();
            enumerator.GetDefaultAudioEndpoint(0, 1, out var device);
            var iid = typeof(IAudioMeterInformation).GUID;
            device.Activate(ref iid, 23, IntPtr.Zero, out var meter);

            double min = 1, max = 0, sum = 0;
            int n = 0;
            var sw = Stopwatch.StartNew();
            while (sw.ElapsedMilliseconds < milliseconds)
            {
                if (meter.GetPeakValue(out float peak) == 0)
                {
                    min = Math.Min(min, peak);
                    max = Math.Max(max, peak);
                    sum += peak;
                    n++;
                }
                Thread.Sleep(20);
            }
            Marshal.ReleaseComObject(meter);
            Marshal.ReleaseComObject(device);
            Marshal.ReleaseComObject(enumerator);
            return n == 0 ? (0, 0, 0) : (min, max, sum / n);
        }

        /// <summary>后台持续采样，返回期间的最大峰值（用来确认某段声音是否真的播出来了）。</summary>
        public static double PeakDuring(int milliseconds)
        {
            var enumerator = (IMMDeviceEnumerator)new MMDeviceEnumerator();
            enumerator.GetDefaultAudioEndpoint(0, 1, out var device);
            var iid = typeof(IAudioMeterInformation).GUID;
            device.Activate(ref iid, 23, IntPtr.Zero, out var meter);

            double max = 0;
            var sw = Stopwatch.StartNew();
            while (sw.ElapsedMilliseconds < milliseconds)
            {
                if (meter.GetPeakValue(out float peak) == 0) max = Math.Max(max, peak);
                Thread.Sleep(10);
            }
            Marshal.ReleaseComObject(meter);
            Marshal.ReleaseComObject(device);
            Marshal.ReleaseComObject(enumerator);
            return max;
        }

        /// <summary>Asterisk 就是护眼精灵休息开始时播的那个系统提示音。</summary>
        public static void PlayAsterisk() => MessageBeep(0x40);
    }
}
