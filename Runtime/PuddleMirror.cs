using UnityEngine;
using UnityEngine.Rendering;
using UnityEngine.Rendering.Universal;

namespace PostApocalypticShaders
{
    /// <summary>Renders the city from below the water line into a texture that the Water shader samples.</summary>
    [DefaultExecutionOrder(100), RequireComponent(typeof(Camera))]
    public class PuddleMirror : MonoBehaviour
    {
        public Camera view;
        [Tooltip("The mirror rests while this is out of view")] public Renderer water;
        public float waterLevel = -0.22f;
        [Range(0.1f, 1)] public float resolution = 0.4f;
        [Range(1, 4), Tooltip("Redraw the reflection every so many frames. It stays in place in between, only moving leaves lag a little.")] public int everyNthFrame = 2;
        [Range(0.2f, 1), Tooltip("Level of detail in the reflection, compared with the real view")] public float detail = 0.4f;
        Camera cam; RenderTexture rt; Vector3 lastPosition; Quaternion lastRotation; int age; float realBias, realScale;
        static readonly int DetailScale = Shader.PropertyToID("_DetailScale");

        void OnEnable() { cam = GetComponent<Camera>(); cam.useOcclusionCulling = false; // it looks from below the street, where nothing was baked
            age = int.MaxValue; RenderPipelineManager.beginCameraRendering += Simplify; RenderPipelineManager.endCameraRendering += Restore; }
        void OnDisable() { RenderPipelineManager.beginCameraRendering -= Simplify; RenderPipelineManager.endCameraRendering -= Restore; Shader.SetGlobalFloat("_CityMirrorOn", 0); if (rt) { cam.targetTexture = null; rt.Release(); Destroy(rt); rt = null; } }

        void Simplify(ScriptableRenderContext _, Camera c)
        {
            if (c != cam) return;
            realBias = QualitySettings.lodBias; realScale = Shader.GetGlobalFloat(DetailScale);
            QualitySettings.lodBias = realBias * detail; Shader.SetGlobalFloat(DetailScale, realScale / detail);
        }
        void Restore(ScriptableRenderContext _, Camera c) { if (c == cam) { QualitySettings.lodBias = realBias; Shader.SetGlobalFloat(DetailScale, realScale); } }

        void LateUpdate()
        {
            var t = view.transform; var p = t.position; var f = t.forward;
            bool jumped = (p - lastPosition).sqrMagnitude > 1 || Quaternion.Angle(t.rotation, lastRotation) > 6;
            if (age < int.MaxValue) age++;
            cam.enabled = !rt || jumped || (age >= everyNthFrame && (!water || water.isVisible));
            if (!cam.enabled) return;
            age = 0; lastPosition = p; lastRotation = t.rotation;

            float scale = GraphicsSettings.currentRenderPipeline is UniversalRenderPipelineAsset urp ? resolution * urp.renderScale : resolution;
            int w = Mathf.Max(64, (int)(view.pixelWidth * scale)), h = Mathf.Max(64, (int)(view.pixelHeight * scale));
            if (!rt || rt.width != w || rt.height != h)
            {
                if (rt) { cam.targetTexture = null; rt.Release(); Destroy(rt); }
                rt = new RenderTexture(w, h, 24, RenderTextureFormat.DefaultHDR) { name = "CityMirror", wrapMode = TextureWrapMode.Clamp };
                cam.targetTexture = rt;
            }
            // A real (not flipped) camera under the water: the shader projects world points with its matrix, so no inverted culling is needed
            transform.SetPositionAndRotation(new Vector3(p.x, 2 * waterLevel - p.y, p.z), Quaternion.LookRotation(new Vector3(f.x, -f.y, f.z), Vector3.up));
            cam.fieldOfView = view.fieldOfView; cam.aspect = view.aspect; cam.nearClipPlane = view.nearClipPlane; cam.farClipPlane = view.farClipPlane;
            cam.ResetProjectionMatrix();
            var m = cam.worldToCameraMatrix; var q = m.MultiplyPoint(new Vector3(0, waterLevel + 0.02f, 0)); var n = m.MultiplyVector(Vector3.up).normalized;
            cam.projectionMatrix = cam.CalculateObliqueMatrix(new Vector4(n.x, n.y, n.z, -Vector3.Dot(q, n)));
            Shader.SetGlobalMatrix("_CityMirrorVP", cam.projectionMatrix * m);
            Shader.SetGlobalTexture("_CityMirror", rt); Shader.SetGlobalFloat("_CityMirrorOn", 1);
        }
    }
}
