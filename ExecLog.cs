using HarmonyLib;

namespace UniTAS.Il2cpp;

internal static class ExecLog
{
    [HarmonyPatch(typeof(Blue.Star.BlueStar), "Exec")]
    [HarmonyPostfix]
    private static void Exec(UnityEngine.Vector2Int __0, Blue.Direction __1, Blue.Star.Node __result)
    {
        if (!MovieRunner.IsRunning) return;
        FrameDriver.Log.LogInfo(
            $"[exec] frame {MovieRunner.CurFrame}: start=({__0.x},{__0.y}) dir={__1} " +
            $"-> target=({__result.Position.x},{__result.Position.y}) cost={__result.Cost} move={__result.Result}");
    }
}