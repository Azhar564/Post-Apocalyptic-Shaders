using System;
using System.Collections;
using UnityEngine;

namespace PostApocalypticShaders
{
    /// <summary>Plays the camera shots one after another, forever. Each shot also moves the mood of the city.</summary>
    [DefaultExecutionOrder(-100)]
    public class CityFilm : MonoBehaviour
    {
        /// <summary>One camera move. The camera goes from From to To while it looks from Look From to Look To.</summary>
        [Serializable]
        public class Shot
        {
            public string name;
            [Min(0)] public float seconds = 6;
            public Vector3 from, to, lookFrom, lookTo;
            [Tooltip("Field of view at the start and the end")] public Vector2 fov = new Vector2(50, 50);
            [Tooltip("Overgrowth at the start and the end")] public Vector2 overgrowth = Vector2.one;
            [Tooltip("Dusk at the start and the end")] public Vector2 dusk;
            [Tooltip("Speed of wind, water and clouds at the start and the end")] public Vector2 speed = Vector2.one;
            [Tooltip("Constant camera speed instead of a soft start and stop")] public bool linear;
        }

        public CityMood city;
        public Camera cam;
        public Shot[] shots = Array.Empty<Shot>();
        [Tooltip("Black screen for the cuts between shots")] public CanvasGroup fade;
        public bool playOnStart = true;

        const float FadeSeconds = 0.45f;

        IEnumerator Start()
        {
            if (!playOnStart || shots.Length == 0) yield break;
            for (int i = 0; ; i = (i + 1) % shots.Length)
            {
                var shot = shots[i];
                if (shot.seconds <= 0) yield return null; // a list of empty shots must not freeze the game
                for (float time = 0; time < shot.seconds; time += Time.deltaTime)
                {
                    Pose(shot, time / shot.seconds);
                    if (fade) fade.alpha = Mathf.Max(1 - time / FadeSeconds, 1 - (shot.seconds - time) / FadeSeconds, 0);
                    yield return null;
                }
            }
        }

        /// <param name="progress">0 at the start of the shot, 1 at the end</param>
        void Pose(Shot shot, float progress)
        {
            float move = shot.linear ? progress : Mathf.SmoothStep(0, 1, progress);
            var position = Vector3.Lerp(shot.from, shot.to, move);
            var target = Vector3.Lerp(shot.lookFrom, shot.lookTo, move);
            cam.transform.SetPositionAndRotation(position, Quaternion.LookRotation(target - position));
            cam.fieldOfView = Mathf.Lerp(shot.fov.x, shot.fov.y, move);

            // Plants start a moment into the shot and are done before it ends. The fast time slows down in the second half.
            float growth = Mathf.Clamp01(progress * 1.25f - 0.1f);
            float slowDown = Mathf.SmoothStep(0, 1, Mathf.Clamp01(progress * 2.4f - 1.3f));
            city.overgrowth = Mathf.Lerp(shot.overgrowth.x, shot.overgrowth.y, growth);
            city.dusk = Mathf.Lerp(shot.dusk.x, shot.dusk.y, progress);
            city.timeScale = Mathf.Lerp(shot.speed.x, shot.speed.y, slowDown);
        }
    }
}
