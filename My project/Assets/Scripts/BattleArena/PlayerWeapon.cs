using System;
using UnityEngine;

namespace BattleArena
{
    public sealed class PlayerWeapon : MonoBehaviour
    {
        [SerializeField] Camera aimCamera;
        [SerializeField] float range = 90f;
        [SerializeField] float damage = 28f;
        [SerializeField] float fireCooldown = 0.18f;

        float _nextFire;

        public void TryFire()
        {
            if (aimCamera == null) return;
            if (Time.time < _nextFire) return;
            _nextFire = Time.time + fireCooldown;

            var ray = new Ray(aimCamera.transform.position, aimCamera.transform.forward);
            var hits = Physics.RaycastAll(ray, range, ~0, QueryTriggerInteraction.Ignore);
            Array.Sort(hits, (a, b) => a.distance.CompareTo(b.distance));

            foreach (var hit in hits)
            {
                if (hit.collider.CompareTag("Player")) continue;

                var hp = hit.collider.GetComponentInParent<Health>();
                if (hp == null || !hit.collider.CompareTag("Bot")) continue;

                hp.TakeDamage(damage);
                return;
            }
        }

        public void SetCamera(Camera cam) => aimCamera = cam;
    }
}
