using System.Collections.Generic;
using Unity.AI.Navigation;
using UnityEngine;
using UnityEngine.AI;
using UnityEngine.EventSystems;
using UnityEngine.InputSystem.UI;
using UnityEngine.UI;

namespace BattleArena
{
    public sealed class ArenaBootstrap : MonoBehaviour
    {
        [SerializeField] int botCount = 8;
        [SerializeField] float arenaHalfSize = 40f;

        Transform _botsRoot;
        GameObject _player;
        readonly List<GameObject> _botObjects = new List<GameObject>();

        void Awake()
        {
            DisableTemplateCamera();
            EnsureEventSystem();
            BuildArenaGeometry();
            BuildUi();
        }

        void Start()
        {
            SpawnPlayer();
            SpawnBots();
            if (MatchManager.Instance != null)
                MatchManager.Instance.BeginMatch(_botObjects.Count);
        }

        void DisableTemplateCamera()
        {
            var main = GameObject.Find("Main Camera");
            if (main != null)
                main.SetActive(false);
        }

        static void EnsureEventSystem()
        {
            if (Object.FindFirstObjectByType<EventSystem>() != null) return;
            new GameObject("EventSystem", typeof(EventSystem), typeof(InputSystemUIInputModule));
        }

        void BuildArenaGeometry()
        {
            var root = new GameObject("Arena");
            root.transform.SetParent(transform, false);

            var ground = GameObject.CreatePrimitive(PrimitiveType.Plane);
            ground.name = "Ground";
            ground.transform.SetParent(root.transform, false);
            ground.transform.localScale = new Vector3(arenaHalfSize / 5f, 1f, arenaHalfSize / 5f);
            ground.GetComponent<Renderer>().sharedMaterial.color = new Color(0.28f, 0.34f, 0.26f);

            float h = 3f;
            float t = 1.2f;
            float span = arenaHalfSize * 2f + t;
            CreateWall(root.transform, new Vector3(0f, h * 0.5f, arenaHalfSize), new Vector3(span, h, t));
            CreateWall(root.transform, new Vector3(0f, h * 0.5f, -arenaHalfSize), new Vector3(span, h, t));
            CreateWall(root.transform, new Vector3(arenaHalfSize, h * 0.5f, 0f), new Vector3(t, h, span));
            CreateWall(root.transform, new Vector3(-arenaHalfSize, h * 0.5f, 0f), new Vector3(t, h, span));

            var surface = root.AddComponent<NavMeshSurface>();
            surface.collectObjects = CollectObjects.Children;
            surface.BuildNavMesh();

            _botsRoot = new GameObject("BotsRoot").transform;
            _botsRoot.SetParent(transform, false);
        }

        static void CreateWall(Transform parent, Vector3 pos, Vector3 size)
        {
            var w = GameObject.CreatePrimitive(PrimitiveType.Cube);
            w.name = "Wall";
            w.transform.SetParent(parent, false);
            w.transform.position = pos;
            w.transform.localScale = size;
            w.GetComponent<Renderer>().sharedMaterial.color = new Color(0.22f, 0.24f, 0.28f);
        }

        void BuildUi()
        {
            var canvasGo = new GameObject("GameCanvas", typeof(Canvas), typeof(CanvasScaler), typeof(GraphicRaycaster));
            var canvas = canvasGo.GetComponent<Canvas>();
            canvas.renderMode = RenderMode.ScreenSpaceOverlay;
            var scaler = canvasGo.GetComponent<CanvasScaler>();
            scaler.uiScaleMode = CanvasScaler.ScaleMode.ScaleWithScreenSize;
            scaler.referenceResolution = new Vector2(1080, 1920);

            var mm = canvasGo.AddComponent<MatchManager>();

            var overlay = new GameObject("EndOverlay", typeof(RectTransform), typeof(Image));
            overlay.transform.SetParent(canvasGo.transform, false);
            var ovr = overlay.GetComponent<RectTransform>();
            ovr.anchorMin = Vector2.zero;
            ovr.anchorMax = Vector2.one;
            ovr.offsetMin = ovr.offsetMax = Vector2.zero;
            overlay.GetComponent<Image>().color = new Color(0f, 0f, 0f, 0.55f);

            var panel = new GameObject("Panel", typeof(RectTransform), typeof(Image));
            panel.transform.SetParent(overlay.transform, false);
            var pr = panel.GetComponent<RectTransform>();
            pr.anchorMin = pr.anchorMax = new Vector2(0.5f, 0.5f);
            pr.sizeDelta = new Vector2(520f, 280f);
            pr.anchoredPosition = Vector2.zero;
            panel.GetComponent<Image>().color = new Color(0.12f, 0.14f, 0.16f, 0.95f);

            var title = new GameObject("Status", typeof(Text));
            title.transform.SetParent(panel.transform, false);
            var titleText = title.GetComponent<Text>();
            titleText.text = "Победа";
            titleText.alignment = TextAnchor.MiddleCenter;
            titleText.color = Color.white;
            titleText.fontSize = 32;
            var tr = title.GetComponent<RectTransform>();
            tr.anchorMin = new Vector2(0f, 0.45f);
            tr.anchorMax = new Vector2(1f, 1f);
            tr.offsetMin = tr.offsetMax = Vector2.zero;

            var btnGo = new GameObject("Restart", typeof(Button), typeof(Image));
            btnGo.transform.SetParent(panel.transform, false);
            var br = btnGo.GetComponent<RectTransform>();
            br.anchorMin = new Vector2(0.5f, 0f);
            br.anchorMax = new Vector2(0.5f, 0f);
            br.pivot = new Vector2(0.5f, 0f);
            br.anchoredPosition = new Vector2(0f, 40f);
            br.sizeDelta = new Vector2(280f, 56f);
            btnGo.GetComponent<Image>().color = new Color(0.85f, 0.55f, 0.25f, 1f);
            var btn = btnGo.GetComponent<Button>();
            var bt = new GameObject("Label", typeof(Text));
            bt.transform.SetParent(btnGo.transform, false);
            var btt = bt.GetComponent<Text>();
            btt.text = "Заново";
            btt.alignment = TextAnchor.MiddleCenter;
            btt.color = new Color(0.15f, 0.1f, 0.05f, 1f);
            btt.fontSize = 22;
            var btr = bt.GetComponent<RectTransform>();
            btr.anchorMin = Vector2.zero;
            btr.anchorMax = Vector2.one;
            btr.offsetMin = btr.offsetMax = Vector2.zero;

            overlay.SetActive(false);
            mm.WireUi(overlay, titleText, btn);

            MobileHUD.Build(canvas);
        }

        void SpawnPlayer()
        {
            _player = new GameObject("Player");
            _player.tag = "Player";
            _player.transform.position = new Vector3(0f, 0.1f, -8f);

            var cc = _player.AddComponent<CharacterController>();
            cc.height = 1.75f;
            cc.radius = 0.38f;
            cc.center = new Vector3(0f, 0.88f, 0f);

            var motor = _player.AddComponent<ThirdPersonMotor>();
            var hp = _player.AddComponent<Health>();
            hp.OnDeath.AddListener(OnPlayerDied);

            var body = GameObject.CreatePrimitive(PrimitiveType.Capsule);
            body.name = "BodyVisual";
            body.transform.SetParent(_player.transform, false);
            body.transform.localPosition = new Vector3(0f, 0.9f, 0f);
            Object.Destroy(body.GetComponent<Collider>());

            var rigGo = new GameObject("CameraRig");
            rigGo.transform.SetParent(_player.transform, false);
            var camGo = new GameObject("PlayerCamera", typeof(Camera), typeof(AudioListener));
            camGo.transform.SetParent(rigGo.transform, false);
            camGo.transform.localPosition = Vector3.zero;
            var cam = camGo.GetComponent<Camera>();
            cam.tag = "MainCamera";
            var rig = rigGo.AddComponent<ThirdPersonCameraRig>();
            rig.SetTarget(_player.transform);

            var weapon = _player.AddComponent<PlayerWeapon>();
            weapon.SetCamera(cam);

            var canvas = Object.FindFirstObjectByType<Canvas>();
            var hud = canvas != null ? canvas.GetComponentInChildren<MobileHUD>() : null;
            hud?.Bind(motor, weapon);
        }

        void OnPlayerDied()
        {
            MatchManager.Instance?.NotifyPlayerDeath();
        }

        void SpawnBots()
        {
            ClearBots();
            float ring = arenaHalfSize * 0.55f;
            for (int i = 0; i < botCount; i++)
            {
                float a = (Mathf.PI * 2f / botCount) * i;
                var pos = new Vector3(Mathf.Cos(a) * ring, 0.1f, Mathf.Sin(a) * ring);
                _botObjects.Add(CreateBot(pos, i));
            }
        }

        GameObject CreateBot(Vector3 position, int index)
        {
            var bot = new GameObject($"Bot_{index}");
            bot.tag = "Bot";
            bot.transform.SetParent(_botsRoot, false);
            var pos = position;
            if (NavMesh.SamplePosition(pos, out var hit, 6f, NavMesh.AllAreas))
                pos = hit.position;
            bot.transform.position = pos;

            var agent = bot.AddComponent<UnityEngine.AI.NavMeshAgent>();
            agent.height = 1.7f;
            agent.radius = 0.4f;
            agent.speed = 4.2f;
            agent.stoppingDistance = 1.5f;
            agent.acceleration = 12f;

            var col = bot.AddComponent<CapsuleCollider>();
            col.height = 1.7f;
            col.radius = 0.35f;
            col.center = new Vector3(0f, 0.85f, 0f);

            var hp = bot.AddComponent<Health>();
            hp.OnDeath.AddListener(() => OnBotDied(bot));

            bot.AddComponent<SimpleBot>();

            var vis = GameObject.CreatePrimitive(PrimitiveType.Capsule);
            vis.name = "Vis";
            vis.transform.SetParent(bot.transform, false);
            vis.transform.localPosition = new Vector3(0f, 0.9f, 0f);
            Object.Destroy(vis.GetComponent<Collider>());
            vis.GetComponent<Renderer>().sharedMaterial.color = new Color(0.55f, 0.22f, 0.2f);

            return bot;
        }

        void OnBotDied(GameObject bot)
        {
            MatchManager.Instance?.NotifyBotKilled();
            if (bot != null)
                Destroy(bot);
        }

        void ClearBots()
        {
            foreach (var b in _botObjects)
            {
                if (b != null)
                    Destroy(b);
            }

            _botObjects.Clear();
        }

        public void RestartArena()
        {
            if (_player != null)
            {
                _player.transform.position = new Vector3(0f, 0.1f, -8f);
                var hp = _player.GetComponent<Health>();
                hp.ResetHealth();
                var motor = _player.GetComponent<ThirdPersonMotor>();
                motor.ResetOrientation();
            }

            SpawnBots();
            if (MatchManager.Instance != null)
                MatchManager.Instance.BeginMatch(_botObjects.Count);
        }
    }
}
