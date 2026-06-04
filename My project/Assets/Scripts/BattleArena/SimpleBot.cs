using UnityEngine;
using UnityEngine.AI;

namespace BattleArena
{
    [RequireComponent(typeof(NavMeshAgent))]
    public sealed class SimpleBot : MonoBehaviour
    {
        [SerializeField] float attackRange = 14f;
        [SerializeField] float stopDistance = 1.8f;
        [SerializeField] float damage = 7f;
        [SerializeField] float fireInterval = 1.35f;

        NavMeshAgent _agent;
        Transform _player;
        float _nextFire;

        void Awake()
        {
            _agent = GetComponent<NavMeshAgent>();
        }

        void Start()
        {
            var p = GameObject.FindGameObjectWithTag("Player");
            if (p != null)
                _player = p.transform;
        }

        void Update()
        {
            if (_player == null || _agent == null || !_agent.isOnNavMesh) return;

            var flat = _player.position - transform.position;
            flat.y = 0f;
            var dist = flat.magnitude;

            if (dist > stopDistance)
            {
                _agent.isStopped = false;
                _agent.SetDestination(_player.position);
            }
            else
            {
                _agent.isStopped = true;
            }

            if (dist <= attackRange && Time.time >= _nextFire)
            {
                TryShoot();
                _nextFire = Time.time + fireInterval;
            }
        }

        void TryShoot()
        {
            if (_player == null) return;
            var eye = transform.position + Vector3.up * 1.45f;
            var to = (_player.position + Vector3.up * 1.1f) - eye;
            if (to.sqrMagnitude < 0.01f) return;
            var dir = to.normalized;
            if (!Physics.Raycast(eye, dir, out var hit, attackRange, ~0, QueryTriggerInteraction.Ignore))
                return;
            if (!hit.collider.CompareTag("Player")) return;
            var hp = hit.collider.GetComponentInParent<Health>();
            hp?.TakeDamage(damage);
        }
    }
}
