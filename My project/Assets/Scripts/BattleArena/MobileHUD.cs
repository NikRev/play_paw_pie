using UnityEngine;
using UnityEngine.EventSystems;
using UnityEngine.UI;
#if ENABLE_INPUT_SYSTEM
using UnityEngine.InputSystem;
#endif

namespace BattleArena
{
    [DefaultExecutionOrder(-100)]
    public sealed class MobileHUD : MonoBehaviour
    {
        ThirdPersonMotor _motor;
        PlayerWeapon _weapon;

        RectTransform _joyBg;
        RectTransform _joyKnob;
        Vector2 _joyCenter;
        internal float _joyRadius = 72f;

        RectTransform _lookZone;

        Button _fireBtn;

        public void Bind(ThirdPersonMotor motor, PlayerWeapon weapon)
        {
            _motor = motor;
            _weapon = weapon;
        }

        public static MobileHUD Build(Canvas parent)
        {
            var root = new GameObject("MobileHUD").AddComponent<MobileHUD>();
            root.transform.SetParent(parent.transform, false);

            var joyGo = new GameObject("Joystick", typeof(RectTransform), typeof(CanvasRenderer), typeof(Image));
            joyGo.transform.SetParent(parent.transform, false);
            var joyBg = joyGo.GetComponent<RectTransform>();
            joyBg.anchorMin = new Vector2(0f, 0f);
            joyBg.anchorMax = new Vector2(0f, 0f);
            joyBg.pivot = new Vector2(0.5f, 0.5f);
            joyBg.anchoredPosition = new Vector2(140f, 140f);
            joyBg.sizeDelta = new Vector2(180f, 180f);
            joyBg.GetComponent<Image>().color = new Color(1f, 1f, 1f, 0.12f);

            var knobGo = new GameObject("Knob", typeof(RectTransform), typeof(CanvasRenderer), typeof(Image));
            knobGo.transform.SetParent(joyBg, false);
            var knob = knobGo.GetComponent<RectTransform>();
            knob.anchorMin = knob.anchorMax = knob.pivot = new Vector2(0.5f, 0.5f);
            knob.anchoredPosition = Vector2.zero;
            knob.sizeDelta = new Vector2(64f, 64f);
            knob.GetComponent<Image>().color = new Color(1f, 0.95f, 0.8f, 0.55f);

            root._joyBg = joyBg;
            root._joyKnob = knob;

            var lookGo = new GameObject("LookZone", typeof(RectTransform), typeof(Image));
            lookGo.transform.SetParent(parent.transform, false);
            var look = lookGo.GetComponent<RectTransform>();
            look.anchorMin = new Vector2(0.35f, 0f);
            look.anchorMax = new Vector2(1f, 1f);
            look.offsetMin = look.offsetMax = Vector2.zero;
            look.GetComponent<Image>().color = new Color(0f, 0f, 0f, 0f);
            look.GetComponent<Image>().raycastTarget = true;
            var lookTrig = lookGo.AddComponent<LookZoneDrag>();
            lookTrig.Init(root);
            root._lookZone = look;

            var fireGo = new GameObject("Fire", typeof(RectTransform), typeof(Image), typeof(Button));
            fireGo.transform.SetParent(parent.transform, false);
            var fireRt = fireGo.GetComponent<RectTransform>();
            fireRt.anchorMin = fireRt.anchorMax = new Vector2(1f, 0f);
            fireRt.pivot = new Vector2(1f, 0f);
            fireRt.anchoredPosition = new Vector2(-32f, 120f);
            fireRt.sizeDelta = new Vector2(120f, 56f);
            fireGo.GetComponent<Image>().color = new Color(0.75f, 0.25f, 0.2f, 0.92f);
            root._fireBtn = fireGo.GetComponent<Button>();
            var fireTextGo = new GameObject("Text", typeof(Text));
            fireTextGo.transform.SetParent(fireGo.transform, false);
            var t = fireTextGo.GetComponent<Text>();
            t.text = "Огонь";
            t.alignment = TextAnchor.MiddleCenter;
            t.color = Color.white;
            t.resizeTextForBestFit = true;
            var tr = fireTextGo.GetComponent<RectTransform>();
            tr.anchorMin = Vector2.zero;
            tr.anchorMax = Vector2.one;
            tr.offsetMin = tr.offsetMax = Vector2.zero;

            var joyDrag = joyGo.AddComponent<JoystickDrag>();
            joyDrag.Init(root, joyBg, knob);

            root._fireBtn.onClick.AddListener(() => root._weapon?.TryFire());

            return root;
        }

        void Start()
        {
            RefreshJoyCenter();
        }

        void RefreshJoyCenter()
        {
            if (_joyBg != null)
                _joyCenter = _joyBg.position;
        }

        void Update()
        {
            if (_motor == null) return;

            Vector2 move = Vector2.zero;

#if ENABLE_INPUT_SYSTEM
            var k = Keyboard.current;
            if (k != null)
            {
                float x = (k.dKey.isPressed || k.rightArrowKey.isPressed ? 1f : 0f) - (k.aKey.isPressed || k.leftArrowKey.isPressed ? 1f : 0f);
                float y = (k.wKey.isPressed || k.upArrowKey.isPressed ? 1f : 0f) - (k.sKey.isPressed || k.downArrowKey.isPressed ? 1f : 0f);
                if (x != 0f || y != 0f)
                    move = new Vector2(x, y);
                if (k.spaceKey.wasPressedThisFrame)
                    _weapon?.TryFire();
            }
#endif

            if (move.sqrMagnitude < 0.01f)
                move = ReadJoystickKnob();

            _motor.MoveInput = Vector2.ClampMagnitude(move, 1f);
        }

        Vector2 ReadJoystickKnob()
        {
            if (_joyKnob == null || _joyBg == null) return Vector2.zero;
            RefreshJoyCenter();
            var delta = (Vector2)_joyKnob.position - _joyCenter;
            var n = delta / _joyRadius;
            return n.sqrMagnitude > 1f ? n.normalized : n;
        }

        public void SetKnobLocal(Vector2 localPos)
        {
            if (_joyKnob != null)
                _joyKnob.localPosition = localPos;
        }

        sealed class JoystickDrag : MonoBehaviour, IPointerDownHandler, IDragHandler, IPointerUpHandler
        {
            MobileHUD _h;
            RectTransform _bg;
            RectTransform _knob;

            public void Init(MobileHUD h, RectTransform bg, RectTransform knob)
            {
                _h = h;
                _bg = bg;
                _knob = knob;
            }

            public void OnPointerDown(PointerEventData eventData) => OnDrag(eventData);

            public void OnDrag(PointerEventData eventData)
            {
                if (_bg == null || _knob == null) return;
                RectTransformUtility.ScreenPointToLocalPointInRectangle(_bg, eventData.position, eventData.pressEventCamera, out var local);
                var clamped = Vector2.ClampMagnitude(local, _h._joyRadius);
                _knob.localPosition = clamped;
            }

            public void OnPointerUp(PointerEventData eventData)
            {
                if (_knob != null)
                    _knob.localPosition = Vector2.zero;
            }
        }

        sealed class LookZoneDrag : MonoBehaviour, IPointerDownHandler, IDragHandler, IPointerUpHandler
        {
            MobileHUD _h;
            Vector2 _last;

            public void Init(MobileHUD h) => _h = h;

            public void OnPointerDown(PointerEventData e) => _last = e.position;

            public void OnDrag(PointerEventData e)
            {
                var d = (Vector2)e.position - _last;
                _last = e.position;
                _h._motor?.AddLookDelta(d);
            }

            public void OnPointerUp(PointerEventData eventData) { }
        }
    }
}
