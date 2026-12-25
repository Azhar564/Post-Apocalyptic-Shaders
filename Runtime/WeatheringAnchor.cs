using UnityEngine;

namespace PostApocalypticShaders
{
    /// <summary>
    /// Keeps rust, peeling paint and dirt stuck to an object that moves. The Ruin shader paints them from world positions,
    /// so this tells it where the object stood originally.
    /// </summary>
    [ExecuteAlways, DefaultExecutionOrder(30)]
    public class WeatheringAnchor : MonoBehaviour
    {
        [Tooltip("World position where the weathering was painted")] public Vector3 position;
        [Tooltip("World rotation where the weathering was painted")] public Quaternion rotation = Quaternion.identity;

        static readonly int Anchor = Shader.PropertyToID("_Anchor"), Anchored = Shader.PropertyToID("_Anchored");

        Renderer[] parts;
        MaterialPropertyBlock block;
        Matrix4x4 last;

        void OnEnable()
        {
            parts = GetComponentsInChildren<Renderer>(true);
            block = new MaterialPropertyBlock();
            last = default;
        }

        void OnDisable()
        {
            foreach (var part in parts)
                if (part) part.SetPropertyBlock(null);
        }

        void LateUpdate()
        {
            var original = Matrix4x4.TRS(position, rotation, Vector3.one);
            var now = Matrix4x4.TRS(transform.position, transform.rotation, Vector3.one);
            var nowToOriginal = original * now.inverse;
            if (nowToOriginal == last) return;

            last = nowToOriginal;
            block.SetMatrix(Anchor, nowToOriginal);
            block.SetFloat(Anchored, 1);
            foreach (var part in parts)
                if (part && part.sharedMaterial && part.sharedMaterial.HasProperty(Anchored)) part.SetPropertyBlock(block);
        }
    }
}
