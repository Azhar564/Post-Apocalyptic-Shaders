using System;
using UnityEngine;
using UnityEngine.EventSystems;
using UnityEngine.Rendering;
using UnityEngine.Rendering.Universal;
using UnityEngine.UI;

namespace PostApocalypticShaders
{
    /// <summary>
    /// On-screen buttons that switch between URP assets while playing. The project's own settings come back when this is disabled.
    /// </summary>
    [DefaultExecutionOrder(-200)]
    public class QualityPicker : MonoBehaviour
    {
        [Serializable]
        public class Option
        {
            public UniversalRenderPipelineAsset pipeline;
            [Tooltip("Higher keeps detailed plants and buildings for longer")] public float lodBias = 2;
            public Button button;
            public Graphic label;
        }

        public Option[] options;
        [Tooltip("Option that is active at the start")] public int startWith;
        public Color selected = new Color(0.72f, 0.86f, 0.36f), normal = new Color(1, 1, 1, 0.08f);
        public Color selectedText = new Color(0.08f, 0.12f, 0.05f), normalText = Color.white;

        RenderPipelineAsset ownPipeline;
        float ownLodBias;

        void Awake()
        {
            for (int i = 0; i < options.Length; i++)
            {
                int index = i;
                options[i].button.onClick.AddListener(() => Pick(index));
            }
            if (!FindFirstObjectByType<EventSystem>()) CreateEventSystem();
        }

        static void CreateEventSystem()
        {
            var events = new GameObject("EventSystem", typeof(EventSystem));
    #if HAS_INPUT_SYSTEM && ENABLE_INPUT_SYSTEM
            events.AddComponent<UnityEngine.InputSystem.UI.InputSystemUIInputModule>();
    #else
            events.AddComponent<StandaloneInputModule>();
    #endif
        }

        void OnEnable()
        {
            ownPipeline = QualitySettings.renderPipeline;
            ownLodBias = QualitySettings.lodBias;
            Pick(startWith);
        }

        void OnDisable()
        {
            QualitySettings.renderPipeline = ownPipeline;
            QualitySettings.lodBias = ownLodBias;
        }

        public void Pick(int index)
        {
            QualitySettings.renderPipeline = options[index].pipeline;
            QualitySettings.lodBias = options[index].lodBias;
            for (int i = 0; i < options.Length; i++)
            {
                options[i].button.targetGraphic.color = i == index ? selected : normal;
                options[i].label.color = i == index ? selectedText : normalText;
            }
        }
    }
}
