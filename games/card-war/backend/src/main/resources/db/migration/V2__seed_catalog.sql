-- V2: Seed 5 Creatures, 15 Cards, and 3 PvE Stages (aligned with Godot CatalogData)

INSERT INTO creature_definitions (code, name, faction, base_hp, base_atk, base_def, rarity, sprite_key, passive_code, passive_description) VALUES
    ('corn_knight', 'Kernel Knight', 'CORN',   44,  8, 3, 'RARE',   'corn_knight', 'TOUGH_HUSK',   'Starts battle with 6 Shield.'),
    ('flame_imp',   'Ember Imp',     'FLAME',  34, 11, 1, 'COMMON', 'flame_imp',   'BLAZING_AURA', '+2 bonus damage with Attack cards.'),
    ('swamp_toad',  'Bog Ribbit',    'SWAMP',  40,  7, 2, 'COMMON', 'swamp_toad',  'VENOM_SKIN',   'Attackers take Poison (3 dmg, 1 turn).'),
    ('plains_pup',  'Clover Pup',    'PLAINS', 38,  8, 2, 'COMMON', 'plains_pup',  'PACK_SPIRIT',  'Heals 3 HP at the start of its team''s turn.'),
    ('flame_drake', 'Cinder Drake',  'FLAME',  48, 10, 2, 'EPIC',   'flame_drake', 'PYRO_SCALE',   'Starts battle with +2 ATK.');

INSERT INTO card_definitions (code, name, card_type, energy_cost, power, effect_json, rarity, artwork_key, description) VALUES
    -- Attack / Strike (5)
    ('atk_claw_swipe',   'Claw Swipe',       'ATTACK', 1,  4, '{"target":"SINGLE_ENEMY"}'::jsonb,                                                        'COMMON', 'atk_claw_swipe',   'Strike 1 enemy for 4 + ATK damage.'),
    ('atk_corn_smash',   'Cob Crusher',      'ATTACK', 2,  8, '{"target":"SINGLE_ENEMY"}'::jsonb,                                                        'COMMON', 'atk_corn_smash',   'Heavy strike for 8 + ATK damage.'),
    ('atk_pierce_fang',  'Venom Fang',       'ATTACK', 2,  5, '{"target":"SINGLE_ENEMY","status":"POISON","status_turns":2,"status_value":4}'::jsonb,   'RARE',   'atk_pierce_fang',  'Deal 5 + ATK damage and Poison (4/turn, 2T).'),
    ('atk_flame_rush',   'Blaze Charge',     'ATTACK', 3, 10, '{"target":"SINGLE_ENEMY","status":"BURN","status_turns":2,"status_value":5}'::jsonb,     'RARE',   'atk_flame_rush',   'Deal 10 + ATK damage and Burn (5/turn, 2T).'),
    ('atk_vampiric_bite','Leech Bite',       'ATTACK', 2,  5, '{"target":"SINGLE_ENEMY","lifesteal":5}'::jsonb,                                          'RARE',   'atk_vampiric_bite','Deal 5 + ATK damage; attacker heals 5 HP.'),
    -- Spell / AoE / Status (5)
    ('spl_fireball',     'Cartoon Fireball', 'SPELL',  2, 12, '{"target":"SINGLE_ENEMY","status":"BURN","status_turns":2,"status_value":4}'::jsonb,     'COMMON', 'spl_fireball',     'Deal 12 dmg to 1 enemy & Burn (4/turn, 2T).'),
    ('spl_meteor_rain',  'Popcorn Meteor',   'SPELL',  3,  9, '{"target":"ALL_ENEMIES"}'::jsonb,                                                         'EPIC',   'spl_meteor_rain',  'Blast ALL enemies for 9 damage each.'),
    ('spl_toxic_cloud',  'Swamp Miasma',     'SPELL',  2,  5, '{"target":"ALL_ENEMIES","status":"POISON","status_turns":2,"status_value":3}'::jsonb,    'RARE',   'spl_toxic_cloud',  'Deal 5 dmg & Poison ALL enemies (3/turn, 2T).'),
    ('spl_zap_bolt',     'Spark Zap',        'SPELL',  1,  7, '{"target":"SINGLE_ENEMY","draw":1}'::jsonb,                                               'COMMON', 'spl_zap_bolt',     'Deal 7 damage to 1 enemy and draw 1 card.'),
    ('spl_acid_splash',  'Ooze Splash',      'SPELL',  3, 14, '{"target":"SINGLE_ENEMY","armor_pierce":true}'::jsonb,                                    'RARE',   'spl_acid_splash',  'Deal 14 armor-piercing damage to 1 enemy.'),
    -- Buff / Heal (5)
    ('buf_honey_heal',   'Meadow Nectar',    'BUFF',   1,  0, '{"target":"SINGLE_ALLY","heal":10}'::jsonb,                                               'COMMON', 'buf_honey_heal',   'Restore 10 HP to 1 ally.'),
    ('buf_bark_shield',  'Husky Shield',     'BUFF',   1,  0, '{"target":"SINGLE_ALLY","shield":10}'::jsonb,                                             'COMMON', 'buf_bark_shield',  'Grant 10 Shield to 1 ally.'),
    ('buf_battle_cry',   'War Horn',         'BUFF',   2,  0, '{"target":"SINGLE_ALLY","atk_buff":4}'::jsonb,                                            'RARE',   'buf_battle_cry',   'Grant +4 ATK to 1 ally for the battle.'),
    ('buf_team_bloom',   'Sunbeam Chorus',   'BUFF',   3,  0, '{"target":"ALL_ALLIES","heal":7,"shield":5}'::jsonb,                                      'EPIC',   'buf_team_bloom',   'Heal ALL allies 7 HP and grant 5 Shield.'),
    ('buf_tactical_prep','Clever Plan',      'BUFF',   1,  0, '{"target":"NONE","draw":2}'::jsonb,                                                       'COMMON', 'buf_tactical_prep','Draw 2 cards immediately.');

INSERT INTO stage_definitions (code, name, difficulty, subtitle, enemy_creatures, enemy_deck, reward_exp, reward_gold) VALUES
    (
        'stage_novice',
        'Meadow Skirmish',
        'NOVICE',
        'Warm up against a friendly meadow squad.',
        '["plains_pup","swamp_toad","flame_imp"]'::jsonb,
        '["atk_claw_swipe","atk_claw_swipe","atk_claw_swipe","atk_corn_smash","atk_corn_smash","spl_zap_bolt","spl_zap_bolt","spl_fireball","buf_honey_heal","buf_honey_heal","buf_bark_shield","buf_bark_shield","atk_vampiric_bite","buf_tactical_prep","spl_toxic_cloud"]'::jsonb,
        50,
        30
    ),
    (
        'stage_challenger',
        'Swamp Showdown',
        'CHALLENGER',
        'Watch out for Poison clouds and armored knights!',
        '["corn_knight","swamp_toad","flame_imp"]'::jsonb,
        '["atk_claw_swipe","atk_claw_swipe","atk_corn_smash","atk_corn_smash","atk_pierce_fang","atk_pierce_fang","spl_toxic_cloud","spl_toxic_cloud","spl_fireball","spl_acid_splash","buf_honey_heal","buf_bark_shield","buf_battle_cry","buf_team_bloom","atk_vampiric_bite"]'::jsonb,
        90,
        60
    ),
    (
        'stage_boss',
        'Volcano Finale',
        'BOSS',
        'Cinder Drake leads an explosive flame assault!',
        '["corn_knight","flame_drake","swamp_toad"]'::jsonb,
        '["atk_corn_smash","atk_corn_smash","atk_flame_rush","atk_flame_rush","atk_pierce_fang","spl_fireball","spl_fireball","spl_meteor_rain","spl_meteor_rain","spl_acid_splash","buf_honey_heal","buf_bark_shield","buf_battle_cry","buf_team_bloom","buf_tactical_prep"]'::jsonb,
        150,
        110
    );
