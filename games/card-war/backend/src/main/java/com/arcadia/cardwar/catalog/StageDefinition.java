package com.arcadia.cardwar.catalog;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import org.hibernate.annotations.JdbcTypeCode;
import org.hibernate.type.SqlTypes;

import java.util.List;

@Entity
@Table(name = "stage_definitions")
public class StageDefinition {

    @Id
    private Long id;

    @Column(nullable = false, unique = true)
    private String code;

    @Column(nullable = false)
    private String name;

    @Column(nullable = false)
    private String difficulty;

    @Column(nullable = false)
    private String subtitle;

    @JdbcTypeCode(SqlTypes.JSON)
    @Column(name = "enemy_creatures", nullable = false, columnDefinition = "jsonb")
    private List<String> enemyCreatures;

    @JdbcTypeCode(SqlTypes.JSON)
    @Column(name = "enemy_deck", nullable = false, columnDefinition = "jsonb")
    private List<String> enemyDeck;

    @Column(name = "reward_exp", nullable = false)
    private int rewardExp;

    @Column(name = "reward_gold", nullable = false)
    private int rewardGold;

    public Long getId() { return id; }
    public String getCode() { return code; }
    public String getName() { return name; }
    public String getDifficulty() { return difficulty; }
    public String getSubtitle() { return subtitle; }
    public List<String> getEnemyCreatures() { return enemyCreatures; }
    public List<String> getEnemyDeck() { return enemyDeck; }
    public int getRewardExp() { return rewardExp; }
    public int getRewardGold() { return rewardGold; }
}
