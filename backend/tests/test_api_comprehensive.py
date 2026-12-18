import os
import sys
from pathlib import Path

os.environ.setdefault('DATABASE_URL', 'sqlite:///finsight_test.db')
BACKEND = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(BACKEND))

import pytest
from app import app, db, User, Transaction, Goal


@pytest.fixture()
def client():
    app.config.update(TESTING=True)
    with app.app_context():
        db.drop_all()
        db.create_all()
    with app.test_client() as test_client:
        yield test_client
    with app.app_context():
        db.drop_all()


def create_user(client, email='test@finsight.ai'):
    response = client.post('/signup', json={
        'name': 'Test User', 'email': email, 'password': 'secure123',
        'phone_number': '9876543210', 'occupation': 'Student',
        'income': 65000, 'financial_goal': 'Emergency Fund',
        'risk': 'Moderate', 'location': 'Chennai'
    })
    assert response.status_code in (200, 201)


@pytest.mark.parametrize('case_id', range(200))
def test_transaction_variations(client, case_id):
    create_user(client)
    kind = 'expense' if case_id % 2 == 0 else 'income'
    amount = 10.0 + case_id
    categories = ['Food & Dining', 'Transportation', 'Shopping', 'Bills & Utilities', 'Healthcare', 'Entertainment', 'Investment', 'Travel', 'Salary', 'Others']
    moods = ['Neutral', 'Happy', 'Sad', 'Stressed', 'Excited']
    response = client.post('/add_transaction', json={
        'user_email': 'test@finsight.ai',
        'amount': amount,
        'description': f'Variation transaction {case_id}',
        'category': categories[case_id % len(categories)],
        'mood': moods[case_id % len(moods)],
        'location': 'Chennai',
        'transaction_type': kind,
    })
    assert response.status_code == 201
    payload = response.get_json()
    assert payload['status'] == 'success'
    assert payload['transaction']['amount'] == amount


@pytest.mark.parametrize('bad_amount', [-100, -1, 0, 'zero', None])
@pytest.mark.parametrize('case_id', range(20))
def test_invalid_transaction_amount_variations(client, bad_amount, case_id):
    create_user(client)
    response = client.post('/add_transaction', json={
        'user_email': 'test@finsight.ai',
        'amount': bad_amount,
        'description': f'Invalid amount case {case_id}',
        'category': 'Others',
        'mood': 'Neutral',
        'location': 'Chennai',
        'transaction_type': 'expense',
    })
    assert response.status_code == 400


def test_health_endpoint(client):
    response = client.get('/health')
    assert response.status_code == 200
    assert response.get_json()['status'] == 'ok'


def test_signup_and_duplicate_email(client):
    create_user(client)
    duplicate = client.post('/signup', json={'name': 'Another', 'email': 'TEST@FINSIGHT.AI', 'password': 'secure123'})
    assert duplicate.status_code == 409


def test_login_success_and_failure(client):
    create_user(client)
    success = client.post('/login', json={'email': 'test@finsight.ai', 'password': 'secure123'})
    failure = client.post('/login', json={'email': 'test@finsight.ai', 'password': 'wrong'})
    assert success.status_code == 200
    assert failure.status_code == 401


def test_check_email(client):
    create_user(client)
    assert client.post('/check_email', json={'email': 'test@finsight.ai'}).status_code == 200
    assert client.post('/check_email', json={'email': 'missing@finsight.ai'}).status_code == 404


def test_get_and_update_user(client):
    create_user(client)
    assert client.get('/user/test@finsight.ai').status_code == 200
    updated = client.put('/update_user_by_email', json={
        'email': 'test@finsight.ai', 'name': 'Updated User',
        'income': 80000, 'location': 'Chennai'
    })
    assert updated.status_code == 200
    assert updated.get_json()['user']['name'] == 'Updated User'


def test_missing_user_endpoints(client):
    assert client.get('/user/missing@finsight.ai').status_code == 404
    assert client.get('/user_dashboard/missing@finsight.ai').status_code == 404
    assert client.get('/user_transactions/missing@finsight.ai').status_code == 200


def test_dashboard_and_transaction_list(client):
    create_user(client)
    client.post('/add_transaction', json={'user_email': 'test@finsight.ai', 'amount': 5000, 'description': 'Groceries', 'category': 'Food & Dining', 'mood': 'Neutral', 'location': 'Chennai', 'transaction_type': 'expense'})
    client.post('/add_transaction', json={'user_email': 'test@finsight.ai', 'amount': 10000, 'description': 'Freelance', 'category': 'Salary', 'mood': 'Happy', 'location': 'Chennai', 'transaction_type': 'income'})
    dashboard = client.get('/user_dashboard/test@finsight.ai')
    transactions = client.get('/user_transactions/test@finsight.ai')
    assert dashboard.status_code == 200
    assert transactions.status_code == 200
    assert transactions.get_json()['count'] == 2
    assert dashboard.get_json()['financial_summary']['total_expenses'] == 5000


def test_stats_suggestions_and_moods(client):
    create_user(client)
    client.post('/add_transaction', json={'user_email': 'test@finsight.ai', 'amount': 2500, 'description': 'Lunch', 'category': 'Food & Dining', 'mood': 'Stressed', 'location': 'Chennai', 'transaction_type': 'expense'})
    assert client.get('/transaction_stats/test@finsight.ai').status_code == 200
    assert client.get('/ai_suggestions/test@finsight.ai').status_code == 200
    moods = client.get('/moods_transactions/test@finsight.ai?days=30')
    assert moods.status_code == 200
    assert 'Stressed' in moods.get_json()['data']


def test_update_and_delete_transaction(client):
    create_user(client)
    created = client.post('/add_transaction', json={'user_email': 'test@finsight.ai', 'amount': 999, 'description': 'Old', 'category': 'Others', 'mood': 'Neutral', 'location': 'Chennai', 'transaction_type': 'expense'})
    transaction_id = created.get_json()['transaction']['id']
    updated = client.put(f'/update_transaction/{transaction_id}', json={'description': 'Updated', 'amount': 1500, 'category': 'Shopping', 'mood': 'Happy'})
    assert updated.status_code == 200
    assert updated.get_json()['transaction']['description'] == 'Updated'
    deleted = client.delete(f'/delete_transaction/{transaction_id}')
    assert deleted.status_code == 200


def test_goals_achievements_and_recent(client):
    create_user(client)
    goal = client.post('/goals', json={'user_email': 'test@finsight.ai', 'title': 'Emergency Fund', 'target': 50000, 'current': 10000, 'category': 'Savings', 'deadline': '2027-12-31'})
    assert goal.status_code == 201
    assert client.get('/goals/test@finsight.ai').status_code == 200
    assert client.get('/achievements/test@finsight.ai').status_code == 200
    assert client.get('/recent_transactions/test@finsight.ai/5').status_code == 200


@pytest.mark.parametrize('endpoint', ['/health', '/signup', '/login', '/goals/test@finsight.ai', '/achievements/test@finsight.ai'])
def test_http_endpoints_resolve(client, endpoint):
    response = client.get(endpoint) if endpoint not in ('/signup', '/login') else client.post(endpoint, json={})
    assert response.status_code in (200, 400, 401, 404, 201)


@pytest.mark.parametrize('category', ['Food & Dining', 'Transportation', 'Shopping', 'Bills & Utilities', 'Healthcare', 'Entertainment', 'Investment', 'Travel', 'Salary', 'Others'])
@pytest.mark.parametrize('mood', ['Neutral', 'Happy', 'Sad', 'Stressed', 'Excited'])
def test_category_and_mood_matrix(client, category, mood):
    create_user(client)
    response = client.post('/add_transaction', json={'user_email': 'test@finsight.ai', 'amount': 100, 'description': f'{category} {mood}', 'category': category, 'mood': mood, 'location': 'Chennai', 'transaction_type': 'expense'})
    assert response.status_code == 201
