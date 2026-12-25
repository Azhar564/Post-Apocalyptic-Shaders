using System;
using System.Collections.Generic;
using UnityEngine;

namespace PostApocalypticShaders.Samples
{
    /// <summary>
    /// Breaks pre-sliced facade chunks off a building as the city's overgrowth rises. Chunks fall as rigidbodies and stay where they land.
    /// When the scene starts (or jumps) past a chunk's moment, the chunk is placed at its saved resting pose instead.
    /// </summary>
    [ExecuteAlways, DefaultExecutionOrder(20)]
    public class FacadeCollapse : MonoBehaviour
    {
        [Serializable]
        public class Piece
        {
            public Rigidbody body;
            [Tooltip("Overgrowth at which this chunk breaks off")] public float breaksAt;
            [Tooltip("Seconds after its wall section cracks")] public float delay;
            public Vector3 push, spin;
            [Tooltip("Window glass bursts out with this chunk")] public bool shatters;
            [Tooltip("Already visible before it breaks off (a sign, not a slice of the wall)")] public bool visibleBefore;
            public Vector3 startPosition, restPosition; public Quaternion restRotation = Quaternion.identity;
            [NonSerialized] public State state; [NonSerialized] public float timer, speed, still, age;
        }
        public enum State { Standing, Cracked, Falling, Resting }

        public CityMood city;
        public Piece[] pieces;
        [Tooltip("How hard chunks are thrown away from the wall")] public float force = 1;
        public ParticleSystem dust, glass;

        const float Jump = 0.12f; // a bigger change of overgrowth in one frame is a cut, not a collapse
        float last = -1, quiet; int moving; GameObject merged; static int mergedOnFrame;

        void OnEnable() { last = -1; quiet = 0; if (pieces != null) foreach (var p in pieces) if (p.body) Stand(p); }

        void Stand(Piece p)
        {
            p.state = State.Standing; p.body.isKinematic = true; p.body.interpolation = RigidbodyInterpolation.None; // interpolation would undo the move below
            p.body.gameObject.SetActive(p.visibleBefore);
            p.body.transform.SetLocalPositionAndRotation(p.startPosition, Quaternion.identity);
        }

        void Rest(Piece p)
        {
            p.state = State.Resting; p.body.isKinematic = true; p.body.interpolation = RigidbodyInterpolation.None;
            p.body.transform.SetLocalPositionAndRotation(p.restPosition, p.restRotation); p.body.gameObject.SetActive(true);
        }

        void Crack(Piece p) { p.state = State.Cracked; p.timer = p.delay; p.body.gameObject.SetActive(true); }

        /// Unity does not save these on the Rigidbody. Without them chunks burst apart where they overlap and never come to rest.
        public static void Prepare(Rigidbody b) { b.sleepThreshold = 0.12f; b.maxDepenetrationVelocity = 1.5f; b.solverIterations = 6; }

        void Release(Piece p)
        {
            p.state = State.Falling; p.speed = p.still = p.age = 0; Prepare(p.body); p.body.isKinematic = false; p.body.interpolation = RigidbodyInterpolation.Interpolate;
            p.body.linearVelocity = transform.TransformDirection(p.push) * force; p.body.angularVelocity = p.spin * force;
            Puff(dust, p.body.worldCenterOfMass, 1, 0.6f);
            if (p.shatters) Puff(glass, p.body.worldCenterOfMass, 8, 1);
        }

        static void Puff(ParticleSystem ps, Vector3 at, int count, float size)
        {
            if (!ps) return;
            for (int i = 0; i < count; i++) ps.Emit(new ParticleSystem.EmitParams { position = at + UnityEngine.Random.insideUnitSphere * 0.5f, startSize = ps.main.startSize.Evaluate(0, UnityEngine.Random.value) * size, applyShapeToPosition = false }, 1);
        }

        void OnDisable() => Unmerge();

        static readonly List<Vector3> points = new(16384), normals = new(16384), origins = new(16384), facing = new(16384), piecePoints = new(256), pieceNormals = new(256), pieceOrigins = new(256);
        static readonly List<Vector2> flags = new(16384); static readonly List<Color> colors = new(16384), pieceColors = new(256); static readonly List<int> triangles = new(32768), pieceTriangles = new(512);

        // Settled rubble is drawn as one mesh instead of hundreds of pieces. The pieces keep their colliders but no longer move.
        void Merge()
        {
            // Shared buffers: fresh lists for every building made enough garbage to cause a visible hiccup
            points.Clear(); normals.Clear(); origins.Clear(); facing.Clear(); colors.Clear(); triangles.Clear(); flags.Clear(); MeshRenderer like = null;
            foreach (var piece in pieces)
            {
                if (piece.state != State.Resting || piece.visibleBefore || !piece.body.TryGetComponent<MeshFilter>(out var f)) continue;
                var m = f.sharedMesh; m.GetVertices(piecePoints); m.GetNormals(pieceNormals); m.GetUVs(2, pieceOrigins); m.GetColors(pieceColors); m.GetTriangles(pieceTriangles, 0);
                int first = points.Count; var pose = piece.body.transform; var at = pose.localPosition; var turn = pose.localRotation;
                for (int i = 0; i < piecePoints.Count; i++) { points.Add(at + turn * piecePoints[i]); normals.Add(turn * pieceNormals[i]); flags.Add(new Vector2(-1, 0)); facing.Add(pieceNormals[i]); origins.Add(pieceOrigins[i]); colors.Add(pieceColors[i]); }
                foreach (int i in pieceTriangles) triangles.Add(first + i);
                like = piece.body.GetComponent<MeshRenderer>(); like.enabled = false; piece.body.isKinematic = true;
            }
            if (!like) return;
            var mesh = new Mesh { name = name + " (merged)", indexFormat = points.Count > 65000 ? UnityEngine.Rendering.IndexFormat.UInt32 : UnityEngine.Rendering.IndexFormat.UInt16 };
            mesh.SetVertices(points); mesh.SetNormals(normals); mesh.SetColors(colors); mesh.SetUVs(1, flags); mesh.SetUVs(2, origins); mesh.SetUVs(3, facing); mesh.SetTriangles(triangles, 0); mesh.UploadMeshData(true);
            merged = new GameObject("Merged rubble") { layer = like.gameObject.layer, hideFlags = HideFlags.DontSave }; merged.transform.SetParent(transform, false);
            merged.AddComponent<MeshFilter>().sharedMesh = mesh; var r = merged.AddComponent<MeshRenderer>(); r.sharedMaterial = like.sharedMaterial; r.shadowCastingMode = like.shadowCastingMode; r.lightProbeUsage = like.lightProbeUsage; r.reflectionProbeUsage = like.reflectionProbeUsage;
        }

        void Unmerge()
        {
            if (!merged) return;
            Destroy(merged.GetComponent<MeshFilter>().sharedMesh); Destroy(merged); merged = null;
            foreach (var p in pieces) if (p.body && p.body.TryGetComponent<MeshRenderer>(out var r)) r.enabled = true;
        }

        void LateUpdate()
        {
            if (!city || pieces == null) return;
            float g = city.overgrowth; bool changed = !Mathf.Approximately(g, last);
            if (Application.isPlaying)
            {
                quiet = changed || moving > 0 ? 0 : quiet + Time.unscaledDeltaTime;
                if (changed) Unmerge();
                else if (!merged && quiet > 0.7f && quiet < 60 && Time.frameCount - mergedOnFrame > 5) { mergedOnFrame = Time.frameCount; Merge(); if (!merged) quiet = 60; } // one building at a time
            }
            if (!changed && moving == 0) return;
            bool cut = !Application.isPlaying || last < 0 || Mathf.Abs(g - last) > Jump; last = g; moving = 0;
            foreach (var p in pieces)
            {
                if (!p.body) continue;
                if (g <= p.breaksAt) { if (p.state != State.Standing) Stand(p); continue; }
                if (p.state == State.Standing) { if (cut) Rest(p); else Crack(p); }
                if (p.state == State.Cracked) { moving++; p.timer -= Time.deltaTime; if (p.timer <= 0) Release(p); }
                else if (p.state == State.Falling)
                {
                    moving++; float v = p.body.linearVelocity.magnitude;
                    if (p.speed > 6 && v < p.speed * 0.6f) Puff(dust, p.body.worldCenterOfMass, 2, Mathf.Clamp(p.speed / 10, 0.7f, 2));
                    p.speed = v; p.age += Time.deltaTime;
                    // Pieces in a pile keep waking each other, so each one is fixed in place as soon as it has come to rest.
                    // Not in the first half second, when a piece is still picking up speed.
                    p.still = v < 0.25f && p.body.angularVelocity.sqrMagnitude < 0.25f ? p.still + Time.deltaTime : 0;
                    if (p.age > 0.5f && (p.body.IsSleeping() || p.still > 0.35f || (p.age > 9 && v < 1))) { p.state = State.Resting; p.body.isKinematic = true; } else if (p.body.position.y < -5) Rest(p);
                }
            }
        }
    }
}
