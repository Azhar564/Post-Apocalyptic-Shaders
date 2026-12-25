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
        [Tooltip("World position and rotation where the weathering was painted")] public Vector3 position; public Quaternion rotation = Quaternion.identity;

        static readonly int Anchor = Shader.PropertyToID("_Anchor"), Anchored = Shader.PropertyToID("_Anchored");
        Renderer[] parts; MaterialPropertyBlock block; Matrix4x4 last;

        void OnEnable() { parts = GetComponentsInChildren<Renderer>(true); block = new MaterialPropertyBlock(); last = default; }
        void OnDisable() { if (parts != null) foreach (var r in parts) if (r) r.SetPropertyBlock(null); }

        void LateUpdate()
        {
            var m = Matrix4x4.TRS(position, rotation, Vector3.one) * Matrix4x4.TRS(transform.position, transform.rotation, Vector3.one).inverse; // now -> then
            if (m == last) return; last = m;
            block.SetMatrix(Anchor, m); block.SetFloat(Anchored, 1);
            foreach (var r in parts) if (r && r.sharedMaterial && r.sharedMaterial.HasProperty(Anchored)) r.SetPropertyBlock(block);
        }
    }
}
