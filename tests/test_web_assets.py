from pathlib import Path
import pytest

ROOT = Path(__file__).resolve().parents[1]
HTML = (ROOT / 'web' / 'index.html').read_text(encoding='utf-8')
JS = (ROOT / 'web' / 'app.js').read_text(encoding='utf-8')
CSS = (ROOT / 'web' / 'style.css').read_text(encoding='utf-8')
THEME = (ROOT / 'web' / 'expense-theme.css').read_text(encoding='utf-8')


@pytest.mark.parametrize('text', [
    'FinSight AI', 'Sign in', 'Create account', 'Currency converter',
    'Savings goals', 'AI insights', 'Use current location', 'Add transaction',
    'Settings', 'Sign out', 'Monthly income', 'Available balance'
])
def test_required_ui_labels(text):
    assert text in HTML


@pytest.mark.parametrize('feature', [
    'detectLocation', 'renderSettings', 'signOut', 'renderConverter',
    'renderAnalytics', 'renderGoals', 'renderInsights', 'renderTransactionTable',
    'mood_breakdown', 'txLocation', 'money=n', 'en-IN', 'currencySymbols'
])
def test_required_javascript_features(feature):
    assert feature in JS


@pytest.mark.parametrize('selector', [
    '.sidebar', '.main', '.stats-grid', '.stat-card', '.content-grid',
    '.panel', '.modal', '.auth-panel', '.transaction-list', '.goal-card'
])
def test_required_css_classes(selector):
    assert selector in CSS or selector in THEME
