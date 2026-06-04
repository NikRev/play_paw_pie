using UnityEngine;
using UnityEngine.Events;

namespace BattleArena
{
    public sealed class Health : MonoBehaviour
    {
        [SerializeField] float maxHealth = 100f;

        public float Current { get; private set; }
        public float MaxHealth => maxHealth;
        public bool IsDead => Current <= 0f;

        public UnityEvent OnDeath;

        void Awake()
        {
            Current = maxHealth;
        }

        public void TakeDamage(float amount)
        {
            if (IsDead || amount <= 0f) return;
            Current = Mathf.Max(0f, Current - amount);
            if (IsDead)
                OnDeath?.Invoke();
        }

        public void ResetHealth()
        {
            Current = maxHealth;
        }
    }
}
