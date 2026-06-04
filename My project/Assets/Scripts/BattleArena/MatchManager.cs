using UnityEngine;
using UnityEngine.UI;

namespace BattleArena
{
    public sealed class MatchManager : MonoBehaviour
    {
        [SerializeField] Text statusText;
        [SerializeField] Button restartButton;
        [SerializeField] GameObject overlayPanel;

        int _aliveBots;
        bool _matchOver;

        public static MatchManager Instance { get; private set; }

        void Awake()
        {
            Instance = this;
        }

        void OnDestroy()
        {
            if (Instance == this)
                Instance = null;
        }

        public void WireUi(GameObject overlay, Text status, Button restart)
        {
            overlayPanel = overlay;
            statusText = status;
            restartButton = restart;
            if (restartButton != null)
            {
                restartButton.onClick.RemoveAllListeners();
                restartButton.onClick.AddListener(OnRestartClicked);
            }

            if (overlayPanel != null)
                overlayPanel.SetActive(false);
        }

        public void BeginMatch(int botCount)
        {
            _aliveBots = botCount;
            _matchOver = false;
            if (overlayPanel != null)
                overlayPanel.SetActive(false);
        }

        public void NotifyBotKilled()
        {
            if (_matchOver) return;
            _aliveBots = Mathf.Max(0, _aliveBots - 1);
            if (_aliveBots == 0)
                EndMatch(true);
        }

        public void NotifyPlayerDeath()
        {
            if (_matchOver) return;
            EndMatch(false);
        }

        void EndMatch(bool won)
        {
            _matchOver = true;
            if (overlayPanel != null)
                overlayPanel.SetActive(true);
            if (statusText != null)
                statusText.text = won ? "Победа — площадка зачищена" : "Поражение";
        }

        void OnRestartClicked()
        {
            var boot = Object.FindFirstObjectByType<ArenaBootstrap>();
            if (boot != null)
                boot.RestartArena();
        }
    }
}
