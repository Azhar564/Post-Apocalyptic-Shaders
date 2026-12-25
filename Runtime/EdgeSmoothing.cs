using UnityEngine;
using UnityEngine.Rendering;
using UnityEngine.Rendering.Universal;

namespace PostApocalypticShaders
{
    /// <summary>Uses FXAA when the active URP asset has no MSAA. URP keeps that switch on the camera, not in the asset.</summary>
    [RequireComponent(typeof(Camera))]
    public class EdgeSmoothing : MonoBehaviour
    {
        void OnEnable()
        {
            QualitySettings.activeQualityLevelChanged += LevelChanged;
            RenderPipelineManager.activeRenderPipelineAssetChanged += AssetChanged;
            Apply();
        }

        void OnDisable()
        {
            QualitySettings.activeQualityLevelChanged -= LevelChanged;
            RenderPipelineManager.activeRenderPipelineAssetChanged -= AssetChanged;
        }

        void LevelChanged(int from, int to) => Apply();
        void AssetChanged(RenderPipelineAsset from, RenderPipelineAsset to) => Apply();

        void Apply()
        {
            if (GraphicsSettings.currentRenderPipeline is UniversalRenderPipelineAsset urp)
                GetComponent<Camera>().GetUniversalAdditionalCameraData().antialiasing = urp.msaaSampleCount > 1 ? AntialiasingMode.None : AntialiasingMode.FastApproximateAntialiasing;
        }
    }
}
