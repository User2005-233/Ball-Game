local GameConfig = {}

GameConfig.CONFIG = {
    Title = "坠落吧！小球",
    Gravity = 1500,
    MoveAccel = 2200,
    MoveSpeed = 420,
    Friction = 0.86,
    JumpSpeed = -620,
    MaxFallSpeed = 980,
    CoyoteTime = 0.10,
    JumpBufferTime = 0.12,
    PlatformBaseSpeed = 78,
    PlatformGap = 72,
    PlatformHeight = 18,
    PlatformMinWidth = 110,
    PlatformMaxWidth = 205,
    PlatformCount = 14,
    TopPenaltyPerSecond = 0.30,
}

GameConfig.DIFFICULTY_TABLE = {
    easy = { name = "简单", speed = 1.00, damage = 1.00, scoreMul = 1.00, startOffset = 0, diamondMul = 1.00, platformScore = 4 },
    normal = { name = "普通", speed = 1.25, damage = 1.00, scoreMul = 1.00, startOffset = 0, diamondMul = 1.25, platformScore = nil },
    hard = { name = "困难", speed = 1.50, damage = 1.50, scoreMul = 1.00, startOffset = 30, diamondMul = 1.50, platformScore = nil },
    nightmare = { name = "噩梦", speed = 1.80, damage = 1.75, scoreMul = 1.50, startOffset = 30, diamondMul = 1.50, platformScore = nil },
    devil = { name = "魔鬼", speed = 2.00, damage = 2.00, scoreMul = 2.00, startOffset = 30, diamondMul = 2.00, platformScore = nil },
}

GameConfig.DIFFICULTY_ORDER = { "easy", "normal", "hard", "nightmare", "devil" }

GameConfig.UPGRADE_CONFIG = {
    hp = { name = "生命值", baseCost = 30, costGrowth = 1.05, valueText = "+3% 最大生命" },
    slow = { name = "时间减缓", baseCost = 100, costGrowth = 1.15, valueText = "平台速度降低，上限30%" },
    resource = { name = "资源获取", baseCost = 30, costGrowth = 1.15, valueText = "+10% 战利品价值" },
    weight = { name = "体重", baseCost = 50, costGrowth = 1.15, valueText = "+1% 下落与跳跃手感" },
    luck = { name = "好运", baseCost = 100, costGrowth = 1.20, valueText = "提升护盾/复活概率" },
}

GameConfig.UPGRADE_ORDER = { "hp", "slow", "resource", "weight", "luck" }

GameConfig.SHOP_CONFIG = {
    startShield = { name = "开局护盾", coinCost = 20, diamondCost = 4, desc = "开局自带5秒护盾" },
    startRevive = { name = "复活图腾", coinCost = 100, diamondCost = 20, desc = "死亡时复活并生成安全板" },
    superDouble = { name = "超级双倍资源卡", coinCost = 50, diamondCost = 10, desc = "开局及每30秒获得5秒资源加成" },
    scoreDouble = { name = "双倍积分卡", coinCost = 20, diamondCost = 4, desc = "开局及每30秒获得5秒积分加成" },
}

GameConfig.SHOP_ORDER = { "startShield", "startRevive", "superDouble", "scoreDouble" }

GameConfig.SIGN_REWARDS = {
    { coins = 30, diamonds = 0 },
    { coins = 45, diamonds = 1 },
    { coins = 60, diamonds = 1 },
    { coins = 80, diamonds = 2 },
    { coins = 100, diamonds = 2 },
    { coins = 130, diamonds = 3 },
    { coins = 180, diamonds = 5 },
}

GameConfig.STAGE_TABLE = {
    {
        t = 0,
        name = "基础教学期",
        speed = 1.00,
        resource = 1.00,
        damage = 1.00,
        platformWeights = { normal = 62, spike = 18 },
        pickupWeights = { coin = 28, diamond = 8, shield = 2, revive = 0.5 },
        voidDisappearTime = 0.60,
        explosionWarningTime = 0.80,
        bounceMultiplier = 1.12,
        platformGap = 76,
        platformCount = 13,
        widthMin = 125,
        widthMax = 220,
    },
    {
        t = 30,
        name = "危险机制期",
        speed = 1.05,
        resource = 1.10,
        damage = 1.30,
        platformWeights = { normal = 42, spike = 15, void = 19, explosive = 16 },
        pickupWeights = { coin = 28, diamond = 8, shield = 2, revive = 0.5, heal = 15 },
        voidDisappearTime = 0.52,
        explosionWarningTime = 0.68,
        bounceMultiplier = 1.12,
        platformGap = 74,
        platformCount = 14,
        widthMin = 118,
        widthMax = 210,
    },
    {
        t = 60,
        name = "资源爆发期",
        speed = 1.15,
        resource = 1.20,
        damage = 1.60,
        platformWeights = { normal = 36, spike = 12, void = 16, explosive = 14, bounce = 20 },
        pickupWeights = { coin = 30, diamond = 9, shield = 2, revive = 0.5, heal = 10, strongHeal = 8, double = 10, magnet = 10 },
        voidDisappearTime = 0.44,
        explosionWarningTime = 0.56,
        bounceMultiplier = 1.18,
        platformGap = 72,
        platformCount = 14,
        widthMin = 112,
        widthMax = 204,
    },
    {
        t = 90,
        name = "空间压缩期",
        speed = 1.25,
        resource = 1.35,
        damage = 1.70,
        platformWeights = { normal = 32, spike = 10, void = 14, explosive = 13, bounce = 16, blink = 7, teleport = 7 },
        pickupWeights = { coin = 30, diamond = 10, shield = 4, revive = 0.8, heal = 8, strongHeal = 12, double = 8, magnet = 8, strongShield = 3, adrenaline = 2 },
        voidDisappearTime = 0.36,
        explosionWarningTime = 0.48,
        bounceMultiplier = 1.23,
        platformGap = 70,
        platformCount = 15,
        widthMin = 106,
        widthMax = 196,
    },
}

GameConfig.PLATFORM_BASE_SCORE = {
    normal = 2,
    spike = 5,
    void = 5,
    explosive = 5,
    bounce = 5,
    blink = 5,
    teleport = 5,
}

GameConfig.PICKUP_VALUE = {
    coin = 1,
    diamond = 1,
    healRate = 0.15,
    strongHealRate = 0.30,
    superHealRate = 0.50,
    shieldDuration = 5.0,
    strongShieldDuration = 7.0,
    adrenalineMaxHpRate = 0.20,
    adrenalineHealRate = 0.20,
}

GameConfig.PLATFORM_COLORS = {
    normal = { 92, 210, 128 },
    spike = { 230, 74, 74 },
    void = { 125, 104, 210 },
    explosive = { 240, 145, 44 },
    bounce = { 78, 190, 245 },
    blink = { 255, 90, 205 },
    teleport = { 77, 230, 210 },
}

return GameConfig
