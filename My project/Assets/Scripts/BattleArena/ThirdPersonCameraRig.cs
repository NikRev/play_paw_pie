using UnityEngine;

namespace BattleArena
{
    public sealed class ThirdPersonCameraRig : MonoBehaviour
    {
        [SerializeField] Transform target;
        [SerializeField] float distance = 5.8f;
        [SerializeField] float height = 2.1f;
        [SerializeField] Vector3 lookOffset = new Vector3(0f, 1.35f, 0f);

        ThirdPersonMotor _motor;
        Transform _cam;

        public void SetTarget(Transform t)
        {
            target = t;
            _motor = target != null ? target.GetComponent<ThirdPersonMotor>() : null;
            _cam = GetComponentInChildren<Camera>()?.transform;
        }

        void LateUpdate()
        {
            if (target == null || _motor == null || _cam == null) return;

            var rot = Quaternion.Euler(0f, _motor.YawDegrees, 0f) * Quaternion.Euler(_motor.PitchDegrees, 0f, 0f);
            var pos = target.position + Vector3.up * height + rot * (Vector3.back * distance);
            _cam.position = pos;
            _cam.LookAt(target.position + lookOffset, Vector3.up);
        }
    }
}
