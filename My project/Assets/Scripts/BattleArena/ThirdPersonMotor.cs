using UnityEngine;

namespace BattleArena
{
    [RequireComponent(typeof(CharacterController))]
    public sealed class ThirdPersonMotor : MonoBehaviour
    {
        [SerializeField] float moveSpeed = 7f;
        [SerializeField] float gravity = -28f;
        [SerializeField] float lookYawMultiplier = 0.22f;
        [SerializeField] float lookPitchMultiplier = 0.18f;

        CharacterController _cc;
        float _vVel;
        Vector2 _lookAccum;

        public float YawDegrees { get; private set; }
        public float PitchDegrees { get; private set; }

        public void ResetOrientation()
        {
            YawDegrees = 0f;
            PitchDegrees = 0f;
        }

        public Vector2 MoveInput { get; set; }

        void Awake()
        {
            _cc = GetComponent<CharacterController>();
        }

        public void AddLookDelta(Vector2 screenDelta)
        {
            _lookAccum += screenDelta;
        }

        void Update()
        {
            ApplyLook();
            MoveWorld();
        }

        void ApplyLook()
        {
            var look = _lookAccum;
            _lookAccum = Vector2.zero;

            YawDegrees += look.x * lookYawMultiplier;
            PitchDegrees -= look.y * lookPitchMultiplier;
            PitchDegrees = Mathf.Clamp(PitchDegrees, -35f, 55f);
        }

        void MoveWorld()
        {
            var rot = Quaternion.Euler(0f, YawDegrees, 0f);
            var dir = rot * new Vector3(MoveInput.x, 0f, MoveInput.y);
            if (dir.sqrMagnitude > 1f)
                dir.Normalize();

            if (_cc.isGrounded)
                _vVel = -2f;
            else
                _vVel += gravity * Time.deltaTime;

            var vel = dir * moveSpeed + Vector3.up * _vVel;
            _cc.Move(vel * Time.deltaTime);
        }
    }
}
