using System;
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
        public enum State { Standing, Cracked, Falling, Resting }

        [Serializable]
        public class Piece
        {
            public Rigidbody body;
            [Tooltip("Overgrowth at which this chunk breaks off")] public float breaksAt;
            [Tooltip("Seconds after its wall section cracks")] public float delay;
            public Vector3 push, spin;
            [Tooltip("Window glass bursts out with this chunk")] public bool shatters;
            [Tooltip("Already visible before it breaks off (a sign, not a slice of the wall)")] public bool visibleBefore;
            public Vector3 startPosition, restPosition;
            public Quaternion restRotation = Quaternion.identity;

            [NonSerialized] public State state;
            [NonSerialized] public float crackTime;  // seconds until it falls
            [NonSerialized] public float speed;      // in the last frame (m/s)
            [NonSerialized] public float fallTime;   // seconds since it broke off
            [NonSerialized] public float stillTime;  // seconds without moving
        }

        public CityMood city;
        public Piece[] pieces;
        [Tooltip("How hard chunks are thrown away from the wall")] public float force = 1;
        public ParticleSystem dust, glass;

        const float JumpSize = 0.12f;       // a bigger change of overgrowth in one frame is a cut, not a collapse
        const float LostBelow = -5;         // a chunk this deep fell through the street
        const float QuietBeforeMerge = 0.7f;
        const int FramesBetweenMerges = 5;  // buildings take turns, so there is no hiccup

        float lastOvergrowth = -1, quietTime;
        int moving;
        bool nothingToMerge;
        MergedRubble merged;
        static int lastMergeFrame;

        void OnEnable()
        {
            lastOvergrowth = -1;
            quietTime = 0;
            nothingToMerge = false;
            if (pieces == null) return;
            foreach (var piece in pieces)
                if (piece.body) Stand(piece);
        }

        void OnDisable() => Unmerge();

        void LateUpdate()
        {
            if (!city || pieces == null) return;
            bool changed = !Mathf.Approximately(city.overgrowth, lastOvergrowth);
            if (Application.isPlaying) UpdateMerging(changed);
            if (changed || moving > 0) UpdatePieces();
        }

        void UpdatePieces()
        {
            float overgrowth = city.overgrowth;
            bool jumped = !Application.isPlaying || lastOvergrowth < 0 || Mathf.Abs(overgrowth - lastOvergrowth) > JumpSize;
            lastOvergrowth = overgrowth;
            moving = 0;

            foreach (var piece in pieces)
            {
                if (!piece.body) continue;
                if (overgrowth <= piece.breaksAt)
                {
                    if (piece.state != State.Standing) Stand(piece);
                    continue;
                }
                if (piece.state == State.Standing)
                {
                    if (jumped) Rest(piece);
                    else Crack(piece);
                }
                if (piece.state == State.Cracked)
                {
                    moving++;
                    piece.crackTime -= Time.deltaTime;
                    if (piece.crackTime <= 0) Release(piece);
                }
                else if (piece.state == State.Falling)
                {
                    moving++;
                    UpdateFalling(piece);
                }
            }
        }

        void UpdateFalling(Piece piece)
        {
            var body = piece.body;
            float speed = body.linearVelocity.magnitude;
            bool hitSomething = piece.speed > 6 && speed < piece.speed * 0.6f;
            if (hitSomething) Puff(dust, body.worldCenterOfMass, 2, Mathf.Clamp(piece.speed / 10, 0.7f, 2));
            piece.speed = speed;
            piece.fallTime += Time.deltaTime;

            // Pieces in a pile keep waking each other, so each one is fixed in place as soon as it has come to rest.
            // Not in the first half second, when a piece is still picking up speed.
            bool still = speed < 0.25f && body.angularVelocity.sqrMagnitude < 0.25f;
            piece.stillTime = still ? piece.stillTime + Time.deltaTime : 0;
            bool settled = body.IsSleeping() || piece.stillTime > 0.35f || (piece.fallTime > 9 && speed < 1);
            if (piece.fallTime > 0.5f && settled)
            {
                piece.state = State.Resting;
                body.isKinematic = true;
            }
            else if (body.position.y < LostBelow) Rest(piece);
        }

        // ---------------------------------------------------------------- The four states of a piece

        void Stand(Piece piece)
        {
            piece.state = State.Standing;
            Place(piece, piece.startPosition, Quaternion.identity);
            piece.body.gameObject.SetActive(piece.visibleBefore);
        }

        void Rest(Piece piece)
        {
            piece.state = State.Resting;
            Place(piece, piece.restPosition, piece.restRotation);
            piece.body.gameObject.SetActive(true);
        }

        static void Place(Piece piece, Vector3 position, Quaternion rotation)
        {
            piece.body.isKinematic = true;
            piece.body.interpolation = RigidbodyInterpolation.None; // interpolation would undo the move
            piece.body.transform.SetLocalPositionAndRotation(position, rotation);
        }

        void Crack(Piece piece)
        {
            piece.state = State.Cracked;
            piece.crackTime = piece.delay;
            piece.body.gameObject.SetActive(true);
        }

        void Release(Piece piece)
        {
            piece.state = State.Falling;
            piece.speed = piece.stillTime = piece.fallTime = 0;

            // Unity does not save these three. Without them chunks burst apart where they overlap and never come to rest.
            var body = piece.body;
            body.sleepThreshold = 0.12f;
            body.maxDepenetrationVelocity = 1.5f;
            body.solverIterations = 6;

            body.isKinematic = false;
            body.interpolation = RigidbodyInterpolation.Interpolate;
            body.linearVelocity = transform.TransformDirection(piece.push) * force;
            body.angularVelocity = piece.spin * force;

            Puff(dust, body.worldCenterOfMass, 1, 0.6f);
            if (piece.shatters) Puff(glass, body.worldCenterOfMass, 8, 1);
        }

        static void Puff(ParticleSystem particles, Vector3 position, int count, float size)
        {
            if (!particles) return;
            for (int i = 0; i < count; i++)
            {
                var one = new ParticleSystem.EmitParams
                {
                    position = position + UnityEngine.Random.insideUnitSphere * 0.5f,
                    startSize = particles.main.startSize.Evaluate(0, UnityEngine.Random.value) * size,
                    applyShapeToPosition = false,
                };
                particles.Emit(one, 1);
            }
        }

        // ---------------------------------------------------------------- Settled rubble becomes one mesh

        void UpdateMerging(bool changed)
        {
            quietTime = changed || moving > 0 ? 0 : quietTime + Time.unscaledDeltaTime;
            if (changed)
            {
                Unmerge();
                nothingToMerge = false;
                return;
            }
            bool myTurn = Time.frameCount - lastMergeFrame > FramesBetweenMerges;
            if (merged != null || nothingToMerge || quietTime <= QuietBeforeMerge || !myTurn) return;

            lastMergeFrame = Time.frameCount;
            merged = MergedRubble.Create(transform, pieces);
            nothingToMerge = merged == null;
        }

        void Unmerge()
        {
            merged?.Remove();
            merged = null;
        }
    }
}
