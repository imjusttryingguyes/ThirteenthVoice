"""Static story contract validator. Does not execute GDScript/Godot."""
import json
from pathlib import Path
p=Path(__file__).parents[1]/'story/house.json'
data=json.loads(p.read_text(encoding='utf-8'))
assert len(data['actions'])>=25
ids=[a['id'] for a in data['actions']]
assert len(set(ids))==len(ids)
assert set(['marta','nor','ruta']).issubset(data['introductions'])
for a in data['actions']:
    assert a['context'] in ('marta','nor','ruta','desk','drawer','toy','portrait','ledger','window','door')
    assert a['text'].strip()
    assert a['cost'] in [0,1]
    for pre in a['requires']:
        assert pre['scope'] in ('world','knowledge','history','operations','commitments')
        assert pre['op'] in ('eq','neq','in','not_in','not_true')
    assert not a['id'].startswith('marta_after_') or any(c['key']=='nor_copy_mode' and c['op']=='neq' for c in a['requires'])
for name in ['nor_formal','nor_supervise','ruta_go','desk_search']:
    a=next(a for a in data['actions'] if a['id']==name)
    assert a['cost']==1 and a['once']
assert next(a for a in data['actions'] if a['id']=='marta_guard')['requires']
print('STORY DATA OK:', len(ids), 'actions, unique IDs and eligibility contracts verified')
