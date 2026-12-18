"""FinSight AI REST API. Shared API for the web client and Flutter client."""
import os
from datetime import datetime, date
from decimal import Decimal
from functools import wraps

from flask import Flask, request, jsonify
from flask_cors import CORS
from flask_sqlalchemy import SQLAlchemy
from werkzeug.security import generate_password_hash, check_password_hash
from sqlalchemy import func

app = Flask(__name__)
app.config['SECRET_KEY'] = os.getenv('SECRET_KEY', 'dev-only-change-this-secret')
app.config['SQLALCHEMY_DATABASE_URI'] = os.getenv('DATABASE_URL', 'sqlite:///finsightai.db')
app.config['SQLALCHEMY_TRACK_MODIFICATIONS'] = False
CORS(app, resources={r"/*": {"origins": os.getenv('CORS_ORIGINS', '*')}})
db = SQLAlchemy(app)

class User(db.Model):
    __tablename__ = 'userdetails'
    id = db.Column(db.Integer, primary_key=True)
    name = db.Column(db.String(100), nullable=False)
    phone_number = db.Column(db.String(20), default='')
    email = db.Column(db.String(160), unique=True, nullable=False, index=True)
    password_hash = db.Column(db.String(255), nullable=False)
    occupation = db.Column(db.String(100), default='')
    income = db.Column(db.Float, nullable=False, default=0)
    financial_goal = db.Column(db.String(120), default='Build savings')
    risk = db.Column(db.String(30), default='Moderate')
    location = db.Column(db.String(120), default='')
    created_at = db.Column(db.DateTime, default=datetime.utcnow)

    def public(self):
        return {'id': self.id, 'name': self.name, 'phone_number': self.phone_number,
                'email': self.email, 'occupation': self.occupation, 'income': self.income,
                'financial_goal': self.financial_goal, 'risk': self.risk, 'location': self.location}

class Transaction(db.Model):
    __tablename__ = 'transactions'
    id = db.Column(db.Integer, primary_key=True)
    user_email = db.Column(db.String(160), db.ForeignKey('userdetails.email'), nullable=False, index=True)
    amount = db.Column(db.Numeric(12, 2), nullable=False)
    description = db.Column(db.String(255), nullable=False)
    category = db.Column(db.String(80), nullable=False, default='Others')
    mood = db.Column(db.String(40), default='Neutral')
    location = db.Column(db.String(160), default='')
    transaction_date = db.Column(db.DateTime, default=datetime.utcnow, index=True)
    transaction_type = db.Column(db.String(12), nullable=False, default='expense')

    def public(self):
        return {'id': self.id, 'user_email': self.user_email, 'amount': float(self.amount),
                'description': self.description, 'category': self.category, 'mood': self.mood,
                'location': self.location, 'transaction_date': self.transaction_date.isoformat(),
                'transaction_type': self.transaction_type}

class Goal(db.Model):
    __tablename__ = 'goals'
    id = db.Column(db.Integer, primary_key=True)
    user_email = db.Column(db.String(160), db.ForeignKey('userdetails.email'), nullable=False, index=True)
    title = db.Column(db.String(160), nullable=False)
    target = db.Column(db.Float, nullable=False)
    current = db.Column(db.Float, nullable=False, default=0)
    category = db.Column(db.String(80), default='Savings')
    deadline = db.Column(db.Date, nullable=False)
    description = db.Column(db.Text, default='')

    def public(self):
        pct = min(100, (self.current / self.target * 100)) if self.target > 0 else 0
        return {'id': self.id, 'title': self.title, 'target': self.target, 'current': self.current,
                'category': self.category, 'deadline': self.deadline.isoformat(),
                'description': self.description, 'progress_percent': round(pct, 1)}

@app.get('/health')
def health():
    return jsonify(status='ok', service='FinSight AI API', timestamp=datetime.utcnow().isoformat())

@app.post('/signup')
def signup():
    data = request.get_json(silent=True) or {}
    required = ['name', 'email', 'password']
    missing = [k for k in required if not str(data.get(k, '')).strip()]
    if missing: return jsonify(status='error', message='Missing required fields', fields=missing), 400
    email = data['email'].strip().lower()
    if User.query.filter_by(email=email).first(): return jsonify(status='error', message='Email already registered'), 409
    try:
        user = User(name=data['name'].strip(), email=email,
            password_hash=generate_password_hash(data['password']), phone_number=data.get('phone_number',''),
            occupation=data.get('occupation',''), income=float(data.get('income') or 0),
            financial_goal=data.get('financial_goal','Build savings'), risk=data.get('risk','Moderate'),
            location=data.get('location',''))
        db.session.add(user); db.session.commit()
        return jsonify(status='success', message='Account created', user=user.public()), 201
    except (ValueError, TypeError) as exc:
        db.session.rollback(); return jsonify(status='error', message=f'Invalid input: {exc}'), 400

@app.post('/login')
def login():
    data = request.get_json(silent=True) or {}
    user = User.query.filter_by(email=str(data.get('email','')).strip().lower()).first()
    if not user or not check_password_hash(user.password_hash, str(data.get('password',''))):
        return jsonify(status='error', message='Invalid email or password'), 401
    return jsonify(status='success', user=user.public())

@app.post('/check_email')
def check_email():
    data = request.get_json(silent=True) or {}
    exists = User.query.filter_by(email=str(data.get('email','')).strip().lower()).first() is not None
    return (jsonify(status='success', message='Email exists') if exists else jsonify(status='error', message='Email not registered')), (200 if exists else 404)

@app.get('/user/<path:email>')
def get_user(email):
    user = User.query.filter_by(email=email.lower()).first()
    return (jsonify(status='success', user=user.public()), 200) if user else (jsonify(status='error', message='User not found'), 404)

@app.route('/update_user_by_email', methods=['PUT'])
def update_user():
    data = request.get_json(silent=True) or {}
    email = str(data.get('email','')).lower()
    user = User.query.filter_by(email=email).first()
    if not user: return jsonify(status='error', message='User not found'), 404
    for key in ['name','phone_number','occupation','financial_goal','risk','location']:
        if key in data: setattr(user, key, data[key])
    if 'income' in data: user.income = float(data['income'])
    db.session.commit()
    return jsonify(status='success', user=user.public())

@app.post('/add_transaction')
def add_transaction():
    data = request.get_json(silent=True) or {}
    email = str(data.get('user_email','')).lower()
    if not User.query.filter_by(email=email).first(): return jsonify(status='error', message='User not found'), 404
    try:
        amount = Decimal(str(data.get('amount','0')))
        if amount <= 0: raise ValueError('Amount must be greater than zero')
        kind = data.get('transaction_type','expense')
        if kind not in ('expense','income'): raise ValueError('Type must be expense or income')
        txn = Transaction(user_email=email, amount=amount, description=str(data.get('description','')).strip(),
            category=data.get('category','Others'), mood=data.get('mood','Neutral'),
            location=data.get('location',''), transaction_type=kind)
        if not txn.description: raise ValueError('Description is required')
        db.session.add(txn); db.session.commit()
        return jsonify(status='success', transaction=txn.public()), 201
    except Exception as exc:
        db.session.rollback(); return jsonify(status='error', message=str(exc)), 400

@app.get('/user_transactions/<path:email>')
def user_transactions(email):
    rows = Transaction.query.filter_by(user_email=email.lower()).order_by(Transaction.transaction_date.desc()).all()
    return jsonify(status='success', transactions=[x.public() for x in rows], count=len(rows))

@app.get('/recent_transactions/<path:email>/<int:limit>')
def recent_transactions(email, limit):
    rows = Transaction.query.filter_by(user_email=email.lower()).order_by(Transaction.transaction_date.desc()).limit(min(limit,100)).all()
    return jsonify(status='success', transactions=[x.public() for x in rows], count=len(rows))

@app.route('/update_transaction/<int:transaction_id>', methods=['PUT'])
def update_transaction(transaction_id):
    txn = db.session.get(Transaction, transaction_id)
    if not txn: return jsonify(status='error', message='Transaction not found'), 404
    data = request.get_json(silent=True) or {}
    for key in ['description','category','mood','location','transaction_type']:
        if key in data: setattr(txn, key, data[key])
    if 'amount' in data: txn.amount = Decimal(str(data['amount']))
    db.session.commit(); return jsonify(status='success', transaction=txn.public())

@app.delete('/delete_transaction/<int:transaction_id>')
def delete_transaction(transaction_id):
    txn = db.session.get(Transaction, transaction_id)
    if not txn: return jsonify(status='error', message='Transaction not found'), 404
    db.session.delete(txn); db.session.commit(); return jsonify(status='success', message='Transaction deleted')

def summary_for(email):
    user = User.query.filter_by(email=email.lower()).first()
    if not user: return None
    rows = Transaction.query.filter_by(user_email=email.lower()).all()
    expenses = sum(float(x.amount) for x in rows if x.transaction_type == 'expense')
    income_tx = sum(float(x.amount) for x in rows if x.transaction_type == 'income')
    savings = float(user.income or 0) + income_tx - expenses
    rate = savings / float(user.income) * 100 if user.income else 0
    categories = {}
    moods = {}
    for x in rows:
        if x.transaction_type == 'expense':
            categories[x.category] = categories.get(x.category,0) + float(x.amount)
            moods[x.mood] = moods.get(x.mood,0) + float(x.amount)
    return user, {'monthly_income':float(user.income or 0), 'total_expenses':round(expenses,2),
        'transaction_income':round(income_tx,2), 'current_savings':round(savings,2),
        'savings_rate':round(rate,2), 'expense_ratio':round(expenses/float(user.income)*100,2) if user.income else 0,
        'category_breakdown':[{'category':k,'amount':round(v,2)} for k,v in categories.items()],
        'mood_breakdown':[{'mood':k,'amount':round(v,2)} for k,v in moods.items()]}

@app.get('/transaction_stats/<path:email>')
def transaction_stats(email):
    result = summary_for(email)
    if not result: return jsonify(status='error', message='User not found'), 404
    return jsonify(status='success', **result[1])

@app.get('/user_dashboard/<path:email>')
def user_dashboard(email):
    result = summary_for(email)
    if not result: return jsonify(status='error', message='User not found'), 404
    user, stats = result
    recent = Transaction.query.filter_by(user_email=email.lower()).order_by(Transaction.transaction_date.desc()).limit(6).all()
    return jsonify(status='success', user_profile=user.public(), financial_summary=stats,
                   recent_transactions=[x.public() for x in recent])

@app.get('/ai_suggestions/<path:email>')
def ai_suggestions(email):
    result = summary_for(email)
    if not result: return jsonify(status='error', message='User not found'), 404
    stats = result[1]; tips=[]
    if stats['savings_rate'] < 20:
        tips.append({'id':'save_more','title':'Strengthen your savings','description':'Your current savings rate is below 20%. Review flexible spending and set an automatic savings target.','priority':'high'})
    else:
        tips.append({'id':'great_saving','title':'Keep your savings momentum','description':'Your savings rate is healthy. Keep reviewing it each month.','priority':'medium'})
    biggest = sorted(stats['category_breakdown'], key=lambda x:x['amount'], reverse=True)
    if biggest: tips.append({'id':'category_review','title':f"Review {biggest[0]['category']}",'description':f"This is your largest expense category at ₹{biggest[0]['amount']:,.2f}. Check whether the spending matches your priorities.",'priority':'medium'})
    return jsonify(status='success', suggestions=tips, count=len(tips), user_stats=stats)

@app.get('/goals/<path:email>')
def get_goals(email):
    rows=Goal.query.filter_by(user_email=email.lower()).order_by(Goal.deadline.asc()).all()
    return jsonify(status='success', goals=[x.public() for x in rows])

@app.post('/goals')
def add_goal():
    data=request.get_json(silent=True) or {}; email=str(data.get('user_email','')).lower()
    if not User.query.filter_by(email=email).first(): return jsonify(status='error',message='User not found'),404
    try:
        goal=Goal(user_email=email,title=data['title'],target=float(data['target']),current=float(data.get('current',0)),
            category=data.get('category','Savings'),deadline=date.fromisoformat(data['deadline']),description=data.get('description',''))
        if goal.target<=0: raise ValueError('Target must be positive')
        db.session.add(goal); db.session.commit(); return jsonify(status='success',goal=goal.public()),201
    except Exception as exc:
        db.session.rollback(); return jsonify(status='error',message=str(exc)),400

@app.get('/achievements/<path:email>')
def achievements(email):
    result=summary_for(email)
    if not result: return jsonify(status='error',message='User not found'),404
    stats=result[1]; items=[]
    if stats['savings_rate']>=20: items.append({'title':'Consistent Saver','description':'Savings rate reached 20% or more.'})
    if stats['total_expenses']>0: items.append({'title':'First Steps','description':'You recorded your first expenses.'})
    return jsonify(status='success',achievements=items)

@app.get('/moods_transactions/<path:email>')
def moods_transactions(email):
    days=max(1,min(int(request.args.get('days',30)),365))
    since=datetime.utcnow().replace(hour=0,minute=0,second=0,microsecond=0)
    from datetime import timedelta
    since -= timedelta(days=days)
    rows=Transaction.query.filter(Transaction.user_email==email.lower(),Transaction.transaction_date>=since,Transaction.transaction_type=='expense').all()
    data={}
    for x in rows:
        entry=data.setdefault(x.mood,{'total':0,'transactions':[]}); entry['total']+=float(x.amount)
        entry['transactions'].append({'amount':float(x.amount),'description':x.description,'date':x.transaction_date.isoformat()})
    return jsonify(status='success',data=data)

@app.errorhandler(404)
def not_found(_): return jsonify(status='error',message='Endpoint not found'),404

with app.app_context():
    db.create_all()

if __name__ == '__main__':
    app.run(host='0.0.0.0', port=int(os.getenv('PORT','8080')), debug=os.getenv('FLASK_DEBUG','0')=='1')
