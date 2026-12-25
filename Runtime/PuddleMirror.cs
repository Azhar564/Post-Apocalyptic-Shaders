using UnityEngine;
using UnityEngine.Rendering;
using UnityEngine.Rendering.Universal;

namespace PostApocalypticShaders
{
    /// <summary>
    /// Films the city from below the water line, into the picture that the Water shader shows as its reflection.
    /// To save time it draws less detail, not every frame, and only while the water is in view.
    /// </summary>
    [DefaultExecutionOrder(100), RequireComponent(typeof(Camera))]
    public class PuddleMirror : MonoBehaviour
    {
        [Tooltip("The camera whose view is mirrored. Empty = the main camera.")] public Camera view;
        [Tooltip("The mirror rests while this is out of view")] public Renderer water;
        public float waterLevel = -0.22f;
        [Range(0.1f, 1), Tooltip("Compared with the screen")] public float resolution = 0.4f;
        [Range(1, 4), Tooltip("Redraw the reflection every so many frames. It stays in place in between, only moving leaves lag a little.")] public int everyNthFrame = 2;
        [Range(0.2f, 1), Tooltip("Level of detail in the reflection, compared with the real view")] public float detail = 0.4f;

        // A bigger move than this in one frame is a cut to another shot, and needs a new picture at once
        const float CutDistance = 1, CutAngle = 6;

        static readonly int
            DetailScale = Shader.PropertyToID("_DetailScale"), MirrorOn = Shader.PropertyToID("_CityMirrorOn"),
            Mirror = Shader.PropertyToID("_CityMirror"), MirrorMatrix = Shader.PropertyToID("_CityMirrorVP");

        Camera mirror;
        RenderTexture picture;
        Vector3 lastPosition;
        Quaternion lastRotation;
        int framesSinceDrawn;
        float fullLodBias, fullDetailScale;

        void OnEnable()
        {
            if (!view) view = Camera.main;
            if (!view)
            {
                Debug.LogWarning("Puddle Mirror needs a camera to mirror. Assign View, or tag a camera as MainCamera.", this);
                enabled = false;
                return;
            }
            mirror = GetComponent<Camera>();
            mirror.useOcclusionCulling = false; // it looks from below the street, where nothing was baked
            framesSinceDrawn = everyNthFrame;
            RenderPipelineManager.beginCameraRendering += LowerDetail;
            RenderPipelineManager.endCameraRendering += RestoreDetail;
        }

        void OnDisable()
        {
            RenderPipelineManager.beginCameraRendering -= LowerDetail;
            RenderPipelineManager.endCameraRendering -= RestoreDetail;
            Shader.SetGlobalFloat(MirrorOn, 0);
            ReleasePicture();
        }

        void LowerDetail(ScriptableRenderContext context, Camera camera)
        {
            if (camera != mirror) return;
            fullLodBias = QualitySettings.lodBias;
            fullDetailScale = Shader.GetGlobalFloat(DetailScale);
            QualitySettings.lodBias = fullLodBias * detail;
            Shader.SetGlobalFloat(DetailScale, fullDetailScale / detail);
        }

        void RestoreDetail(ScriptableRenderContext context, Camera camera)
        {
            if (camera != mirror) return;
            QualitySettings.lodBias = fullLodBias;
            Shader.SetGlobalFloat(DetailScale, fullDetailScale);
        }

        void LateUpdate()
        {
            if (!view) { enabled = false; return; } // the camera was destroyed

            var position = view.transform.position;
            var rotation = view.transform.rotation;
            bool cut = (position - lastPosition).sqrMagnitude > CutDistance * CutDistance || Quaternion.Angle(rotation, lastRotation) > CutAngle;
            bool due = ++framesSinceDrawn >= everyNthFrame && (!water || water.isVisible);
            mirror.enabled = !picture || cut || due;
            if (!mirror.enabled) return;

            framesSinceDrawn = 0;
            lastPosition = position;
            lastRotation = rotation;
            PreparePicture();
            PlaceMirrorCamera(position, view.transform.forward);
            Shader.SetGlobalTexture(Mirror, picture);
            Shader.SetGlobalFloat(MirrorOn, 1);
        }

        void PreparePicture()
        {
            float scale = GraphicsSettings.currentRenderPipeline is UniversalRenderPipelineAsset urp ? resolution * urp.renderScale : resolution;
            int width = Mathf.Max(64, (int)(view.pixelWidth * scale)), height = Mathf.Max(64, (int)(view.pixelHeight * scale));
            if (picture && picture.width == width && picture.height == height) return;

            ReleasePicture();
            picture = new RenderTexture(width, height, 24, RenderTextureFormat.DefaultHDR) { name = "City mirror", wrapMode = TextureWrapMode.Clamp };
            mirror.targetTexture = picture;
        }

        void ReleasePicture()
        {
            if (!picture) return;
            mirror.targetTexture = null;
            picture.Release();
            Destroy(picture);
            picture = null;
        }

        // A real camera under the water instead of a flipped picture: the shader looks up world points with its matrix,
        // so nothing has to be drawn inside out.
        void PlaceMirrorCamera(Vector3 position, Vector3 forward)
        {
            var below = new Vector3(position.x, 2 * waterLevel - position.y, position.z);
            transform.SetPositionAndRotation(below, Quaternion.LookRotation(new Vector3(forward.x, -forward.y, forward.z), Vector3.up));
            mirror.fieldOfView = view.fieldOfView;
            mirror.aspect = view.aspect;
            mirror.nearClipPlane = view.nearClipPlane;
            mirror.farClipPlane = view.farClipPlane;
            mirror.ResetProjectionMatrix();

            // Cut away everything below the water line, or the street would hide the city
            var worldToMirror = mirror.worldToCameraMatrix;
            var surface = worldToMirror.MultiplyPoint(new Vector3(0, waterLevel + 0.02f, 0));
            var up = worldToMirror.MultiplyVector(Vector3.up).normalized;
            mirror.projectionMatrix = mirror.CalculateObliqueMatrix(new Vector4(up.x, up.y, up.z, -Vector3.Dot(surface, up)));
            Shader.SetGlobalMatrix(MirrorMatrix, mirror.projectionMatrix * worldToMirror);
        }
    }
}
