require "LuaScripts/Utilities/Sample"

local vg_ = nil
local fontReady_ = false

local gameState_ = "menu"
local time_ = 0.0
local runTime_ = 0.0
local score_ = 0
local scoreFloat_ = 0.0
local highScore_ = 0
local coins_ = 0
local diamonds_ = 0
local runCoins_ = 0
local runDiamonds_ = 0
local settlementCoins_ = 0
local settlementDiamonds_ = 0
local settled_ = false
local milestoneBuff_ = 1.0
local nextMilestone_ = 50
local milestoneText_ = ""
local milestoneTimer_ = 0.0
local damageFlash_ = 0.0
local collectPulse_ = 0.0
local touchLeft_ = false
local touchRight_ = false
local touchJump_ = false
local lastStageBonus_ = 0
local topDamageTimer_ = 0.0
local activeMode_ = "normal"
local selectedDifficultyKey_ = "normal"
local menuPage_ = "home"
local uiButtons_ = {}
local uiMessage_ = ""
local uiMessageTimer_ = 0.0
local challengeRunsLeft_ = 2
local challengeAdExtraLeft_ = 3
local challengeRewardAdLeft_ = 1
local challengeRewardDoubleByAd_ = false
local challengeCompleted_ = false
local signDay_ = 1
local signedToday_ = false
local settlementNote_ = ""
local pickupResourceDoubleTimer_ = 0.0
local autoResourceDoubleTimer_ = 0.0
local autoScoreDoubleTimer_ = 0.0
local nextAutoBuffTime_ = 30.0
local runHasSuperDouble_ = false
local runHasScoreDouble_ = false
local coyoteTimer_ = 0.0
local jumpBufferTimer_ = 0.0
local maxFallSpeedSeen_ = 0.0
local platformLandings_ = 0
local damageTakenTotal_ = 0.0
local pickupsCollected_ = 0
local longestSurvival_ = 0.0
local tuningPanel_ = true

local upgrades_ = {
    hp = 0,
    slow = 0,
    resource = 0,
    weight = 0,
    luck = 0,
}

local inventory_ = {
    startShield = 0,
    startRevive = 0,
    superDouble = 0,
    scoreDouble = 0,
}

local loadout_ = {
    startShield = false,
    startRevive = false,
    superDouble = false,
    scoreDouble = false,
}

local highScoresByDifficulty_ = {
    easy = 0,
    normal = 0,
    hard = 0,
    nightmare = 0,
    devil = 0,
    challenge = 0,
}

local layout_ = {
    physW = 1280,
    physH = 720,
    dpr = 1.0,
    w = 1280,
    h = 720,
}

local player_ = {
    x = 0,
    y = 0,
    vx = 0,
    vy = 0,
    radius = 18,
    maxHp = 100,
    hp = 100,
    shield = 0.0,
    revive = 0,
    onPlatform = false,
}

local platforms_ = {}
local pickups_ = {}
local particles_ = {}

local GameConfig = require "GameConfig"
local CONFIG = GameConfig.CONFIG
local DIFFICULTY_TABLE = GameConfig.DIFFICULTY_TABLE
---@type table
local DIFFICULTY = DIFFICULTY_TABLE.normal
local DIFFICULTY_ORDER = GameConfig.DIFFICULTY_ORDER
local UPGRADE_CONFIG = GameConfig.UPGRADE_CONFIG
local UPGRADE_ORDER = GameConfig.UPGRADE_ORDER
local SHOP_CONFIG = GameConfig.SHOP_CONFIG
local SHOP_ORDER = GameConfig.SHOP_ORDER
local SIGN_REWARDS = GameConfig.SIGN_REWARDS
local STAGE_TABLE = GameConfig.STAGE_TABLE
local PLATFORM_BASE_SCORE = GameConfig.PLATFORM_BASE_SCORE
local PICKUP_VALUE = GameConfig.PICKUP_VALUE
local PLATFORM_COLORS = GameConfig.PLATFORM_COLORS

local function Clamp(v, minValue, maxValue)
    if v < minValue then return minValue end
    if v > maxValue then return maxValue end
    return v
end

local function Lerp(a, b, t)
    return a + (b - a) * t
end

local function RecalcLayout()
    local graphics = GetGraphics()
    layout_.physW = graphics:GetWidth()
    layout_.physH = graphics:GetHeight()
    layout_.dpr = graphics:GetDPR()
    if layout_.dpr <= 0 then layout_.dpr = 1.0 end
    layout_.w = layout_.physW / layout_.dpr
    layout_.h = layout_.physH / layout_.dpr
end


local function WeightedChoice(weights)
    local total = 0
    for _, weight in pairs(weights) do
        total = total + weight
    end
    if total <= 0 then return nil end

    local roll = math.random() * total
    local cumulative = 0
    for kind, weight in pairs(weights) do
        cumulative = cumulative + weight
        if roll <= cumulative then
            return kind
        end
    end

    return nil
end

local function ShowMessage(text)
    uiMessage_ = text
    uiMessageTimer_ = 1.6
    -- stable UI feedback only; avoid noisy runtime logs
end

local function ClearButtons()
    uiButtons_ = {}
end

local function AddButton(id, x, y, w, h, label, action, enabled)
    table.insert(uiButtons_, {
        id = id,
        x = x,
        y = y,
        w = w,
        h = h,
        label = label,
        action = action,
        enabled = enabled ~= false,
    })
end

local function HitButton(x, y)
    for i = #uiButtons_, 1, -1 do
        local b = uiButtons_[i]
        if b.enabled and x >= b.x and x <= b.x + b.w and y >= b.y and y <= b.y + b.h then
            return b
        end
    end
    return nil
end

local function GetUpgradeCost(key)
    local cfg = UPGRADE_CONFIG[key]
    local level = upgrades_[key] or 0
    return math.floor(cfg.baseCost * (cfg.costGrowth ^ level))
end

local function GetHpUpgradeMultiplier()
    return 1.03 ^ upgrades_.hp
end

local function GetSlowMultiplier()
    return math.max(0.70, 1.0 - upgrades_.slow * 0.03)
end

local function GetResourceUpgradeMultiplier()
    return 1.0 + upgrades_.resource * 0.10
end

local function GetWeightMultiplier()
    return 1.0 + upgrades_.weight * 0.01
end

local function GetLuckBonus()
    return upgrades_.luck
end

local function BuyUpgrade(key)
    local cost = GetUpgradeCost(key)
    if coins_ < cost then
        ShowMessage("金币不足，无法升级" .. UPGRADE_CONFIG[key].name)
        return
    end
    coins_ = coins_ - cost
    upgrades_[key] = upgrades_[key] + 1
    ShowMessage(UPGRADE_CONFIG[key].name .. " 升到 Lv." .. upgrades_[key])
end

local function BuyShopItem(key, useDiamond)
    local cfg = SHOP_CONFIG[key]
    if useDiamond then
        if diamonds_ < cfg.diamondCost then
            ShowMessage("钻石不足，无法购买" .. cfg.name)
            return
        end
        diamonds_ = diamonds_ - cfg.diamondCost
    else
        if coins_ < cfg.coinCost then
            ShowMessage("金币不足，无法购买" .. cfg.name)
            return
        end
        coins_ = coins_ - cfg.coinCost
    end
    inventory_[key] = inventory_[key] + 1
    ShowMessage("购买成功：" .. cfg.name)
end

local function ToggleLoadout(key)
    if inventory_[key] <= 0 and not loadout_[key] then
        ShowMessage("背包没有可勾选的" .. SHOP_CONFIG[key].name)
        return
    end
    loadout_[key] = not loadout_[key]
    ShowMessage((loadout_[key] and "已勾选：" or "已取消：") .. SHOP_CONFIG[key].name)
end

local function ExchangeDiamonds()
    if diamonds_ < 15 then
        ShowMessage("钻石不足：需要15钻石兑换50金币")
        return
    end
    diamonds_ = diamonds_ - 15
    coins_ = coins_ + 50
    ShowMessage("兑换成功：钻石-15，金币+50")
end

local function ClaimSignReward()
    if signedToday_ then
        ShowMessage("今天已经签到过了")
        return
    end
    local reward = SIGN_REWARDS[signDay_]
    coins_ = coins_ + reward.coins
    diamonds_ = diamonds_ + reward.diamonds
    signedToday_ = true
    ShowMessage(string.format("签到第%d天：金币+%d 钻石+%d", signDay_, reward.coins, reward.diamonds))
    signDay_ = signDay_ % 7 + 1
end

local function SetDifficulty(key)
    selectedDifficultyKey_ = key
    DIFFICULTY = DIFFICULTY_TABLE[key]
    ShowMessage("已选择难度：" .. DIFFICULTY.name)
end

local function GoMenuPage(page)
    menuPage_ = page
    uiButtons_ = {}
end

local function CurrentStageTime()
    return runTime_ + DIFFICULTY.startOffset
end

local function GetStageConfig()
    local t = CurrentStageTime()
    local cfg = STAGE_TABLE[1]
    for i = 1, #STAGE_TABLE do
        if t >= STAGE_TABLE[i].t then
            cfg = STAGE_TABLE[i]
        end
    end

    if t > 120 then
        local extra = math.min(3, math.floor((t - 120) / 30) + 1)
        return {
            t = cfg.t,
            name = cfg.name,
            speed = cfg.speed + extra * 0.10,
            resource = cfg.resource + extra * 0.10,
            damage = cfg.damage + extra * 0.10,
            platformWeights = cfg.platformWeights,
            pickupWeights = cfg.pickupWeights,
            voidDisappearTime = math.max(0.24, cfg.voidDisappearTime - extra * 0.03),
            explosionWarningTime = math.max(0.34, cfg.explosionWarningTime - extra * 0.03),
            bounceMultiplier = cfg.bounceMultiplier + extra * 0.03,
        }
    end

    return cfg
end

local function AddScore(amount)
    local scoreBuff = autoScoreDoubleTimer_ > 0 and 2.0 or 1.0
    scoreFloat_ = scoreFloat_ + amount * DIFFICULTY.scoreMul * scoreBuff
    score_ = math.floor(scoreFloat_)
    while score_ >= nextMilestone_ do
        milestoneBuff_ = milestoneBuff_ + 0.10
        milestoneText_ = "积分里程碑：当前收益 +10%!"
        milestoneTimer_ = 1.5
        nextMilestone_ = nextMilestone_ + 50
    end
end

local function SpawnParticle(x, y, color, count)
    for i = 1, count do
        local angle = math.random() * math.pi * 2
        local speed = 45 + math.random() * 170
        table.insert(particles_, {
            x = x,
            y = y,
            vx = math.cos(angle) * speed,
            vy = math.sin(angle) * speed - 70,
            life = 0.45 + math.random() * 0.45,
            maxLife = 0.9,
            color = color,
        })
    end
end


local function SettleRunRewards()
    if settled_ then return end
    settled_ = true

    if activeMode_ == "challenge" then
        settlementCoins_ = 0
        local completionBonus = challengeCompleted_ and 12 or 0
        local baseReward = runDiamonds_ + completionBonus
        settlementDiamonds_ = challengeCompleted_ and baseReward * 3 or baseReward
        if challengeRewardDoubleByAd_ then
            settlementDiamonds_ = settlementDiamonds_ * 2
        end
        diamonds_ = diamonds_ + settlementDiamonds_
        if challengeCompleted_ then
            settlementNote_ = challengeRewardDoubleByAd_ and "挑战成功+广告双倍：高额钻石已带出" or "挑战成功：钻石三倍并追加通关奖励"
        else
            settlementNote_ = challengeRewardDoubleByAd_ and "广告双倍：失败奖励翻倍" or "挑战失败：带出已收集钻石"
        end
    else
        settlementCoins_ = math.floor(score_ / 10) + runCoins_
        local simpleDiamondBase = math.max(0, math.floor(runTime_ / 30) * 5)
        settlementDiamonds_ = math.floor(simpleDiamondBase * DIFFICULTY.diamondMul) + runDiamonds_
        coins_ = coins_ + settlementCoins_
        diamonds_ = diamonds_ + settlementDiamonds_
        settlementNote_ = "普通模式结算"
    end

    longestSurvival_ = math.max(longestSurvival_, runTime_)
end

local function Damage(amount, reason)
    if gameState_ ~= "playing" then return end
    if player_.shield > 0 then
        player_.shield = math.max(0, player_.shield - 1.2)
        SpawnParticle(player_.x, player_.y, { 255, 225, 90 }, 8)
        return
    end

    damageTakenTotal_ = damageTakenTotal_ + amount
    player_.hp = player_.hp - amount
    damageFlash_ = 0.35
    SpawnParticle(player_.x, player_.y, { 255, 70, 70 }, 12)

    if player_.hp <= 0 then
        if player_.revive > 0 then
            player_.revive = player_.revive - 1
            player_.hp = player_.maxHp
            player_.x = layout_.w * 0.5
            player_.y = layout_.h * 0.48
            player_.vx = 0
            player_.vy = 0
            player_.shield = 2.0
            table.insert(platforms_, {
                x = layout_.w * 0.5,
                y = layout_.h * 0.58,
                w = 190,
                h = CONFIG.PlatformHeight,
                type = "normal",
                touched = false,
                timer = 0,
                warning = 0,
            })
            milestoneText_ = "复活图腾触发：安全板已生成"
            milestoneTimer_ = 1.2
        else
            gameState_ = "gameover"
            highScore_ = math.max(highScore_, score_)
            if activeMode_ == "normal" then
                highScoresByDifficulty_[selectedDifficultyKey_] = math.max(highScoresByDifficulty_[selectedDifficultyKey_], score_)
            end
            SettleRunRewards()
            longestSurvival_ = math.max(longestSurvival_, runTime_)
        end
    end
end


local function FinishChallengeSuccess()
    if gameState_ ~= "playing" or activeMode_ ~= "challenge" then return end
    challengeCompleted_ = true
    gameState_ = "gameover"
    highScoresByDifficulty_.challenge = math.max(highScoresByDifficulty_.challenge, math.floor(runTime_))
    SettleRunRewards()
    ShowMessage("60秒钻石挑战通关")
end

local function ChoosePlatformType()
    if activeMode_ == "challenge" then
        return WeightedChoice({ normal = 68, spike = 32 }) or "normal"
    end
    local stage = GetStageConfig()
    return WeightedChoice(stage.platformWeights) or "normal"
end

local function SpawnPickup(platform)
    local stage = GetStageConfig()
    local kind = nil
    if activeMode_ == "challenge" then
        kind = WeightedChoice({ diamond = 45 })
    else
        kind = WeightedChoice(stage.pickupWeights)
    end
    if kind == nil then return end

    table.insert(pickups_, {
        x = platform.x + math.random(-math.floor(platform.w * 0.35), math.floor(platform.w * 0.35)),
        y = platform.y - 34,
        kind = kind,
        vy = 0,
        life = 30,
    })
end


local function GetChallengeSpeedMultiplier()
    if runTime_ >= 50 then return 2.25 end
    if runTime_ >= 40 then return 1.90 end
    if runTime_ >= 30 then return 1.60 end
    if runTime_ >= 20 then return 1.25 end
    return 1.00
end

local function GetPlatformTuning()
    local stage = GetStageConfig()
    if activeMode_ == "challenge" then
        local speed = GetChallengeSpeedMultiplier()
        return {
            gap = math.max(62, CONFIG.PlatformGap - (speed - 1.0) * 10),
            count = 15,
            widthMin = 112,
            widthMax = 205,
        }
    end
    return {
        gap = stage.platformGap or CONFIG.PlatformGap,
        count = stage.platformCount or CONFIG.PlatformCount,
        widthMin = stage.widthMin or CONFIG.PlatformMinWidth,
        widthMax = stage.widthMax or CONFIG.PlatformMaxWidth,
    }
end

local function CreatePlatform(y, forceType)
    local tuning = GetPlatformTuning()
    local w = math.random(tuning.widthMin, tuning.widthMax)
    local x = math.random(math.floor(w * 0.55), math.floor(layout_.w - w * 0.55))
    local p = {
        x = x,
        y = y,
        w = w,
        h = CONFIG.PlatformHeight,
        type = forceType or ChoosePlatformType(),
        touched = false,
        timer = 0,
        warning = 0,
    }
    table.insert(platforms_, p)
    SpawnPickup(p)
end

local function ApplyLoadout()
    if loadout_.startShield and inventory_.startShield > 0 then
        inventory_.startShield = inventory_.startShield - 1
        player_.shield = math.max(player_.shield, PICKUP_VALUE.shieldDuration)
        loadout_.startShield = false
    end
    if loadout_.startRevive and inventory_.startRevive > 0 then
        inventory_.startRevive = inventory_.startRevive - 1
        player_.revive = player_.revive + 1
        loadout_.startRevive = false
    end
    if loadout_.superDouble and inventory_.superDouble > 0 then
        inventory_.superDouble = inventory_.superDouble - 1
        autoResourceDoubleTimer_ = 5.0
        runHasSuperDouble_ = true
        loadout_.superDouble = false
    end
    if loadout_.scoreDouble and inventory_.scoreDouble > 0 then
        inventory_.scoreDouble = inventory_.scoreDouble - 1
        autoScoreDoubleTimer_ = 5.0
        runHasScoreDouble_ = true
        loadout_.scoreDouble = false
    end
end

local function ResetGame()
    RecalcLayout()
    gameState_ = "playing"
    runTime_ = 0
    score_ = 0
    scoreFloat_ = 0.0
    runCoins_ = 0
    runDiamonds_ = 0
    settlementCoins_ = 0
    settlementDiamonds_ = 0
    settled_ = false
    settlementNote_ = ""
    pickupResourceDoubleTimer_ = 0
    coyoteTimer_ = 0
    jumpBufferTimer_ = 0
    maxFallSpeedSeen_ = 0
    platformLandings_ = 0
    damageTakenTotal_ = 0
    pickupsCollected_ = 0
    autoResourceDoubleTimer_ = 0
    autoScoreDoubleTimer_ = 0
    nextAutoBuffTime_ = 30
    runHasSuperDouble_ = false
    runHasScoreDouble_ = false
    milestoneBuff_ = 1.0
    nextMilestone_ = 50
    milestoneText_ = ""
    milestoneTimer_ = 0
    damageFlash_ = 0
    lastStageBonus_ = 0
    topDamageTimer_ = 0
    touchLeft_ = false
    touchRight_ = false
    touchJump_ = false
    platforms_ = {}
    pickups_ = {}
    particles_ = {}

    local firstPlatformY = layout_.h * 0.46
    player_.x = layout_.w * 0.5
    player_.y = firstPlatformY - CONFIG.PlatformHeight * 0.5 - player_.radius
    player_.vx = 0
    player_.vy = 0
    player_.maxHp = 100 * GetHpUpgradeMultiplier()
    player_.hp = player_.maxHp
    player_.shield = 0
    player_.revive = 0
    player_.onPlatform = true
    ApplyLoadout()

    table.insert(platforms_, {
        x = layout_.w * 0.5,
        y = firstPlatformY,
        w = math.min(240, layout_.w * 0.42),
        h = CONFIG.PlatformHeight,
        type = "normal",
        touched = true,
        timer = 0,
        warning = 0,
    })

    local tuning = GetPlatformTuning()
    local startY = firstPlatformY + tuning.gap
    for i = 2, tuning.count do
        local y = startY + (i - 2) * tuning.gap
        CreatePlatform(y, i <= 3 and "normal" or nil)
    end

    ShowMessage("开始：" .. DIFFICULTY.name)
end

local function ReturnToMenu()
    gameState_ = "menu"
    menuPage_ = "home"
    damageFlash_ = 0
    collectPulse_ = 0
    milestoneTimer_ = 0
    milestoneText_ = ""
    topDamageTimer_ = 0
    touchLeft_ = false
    touchRight_ = false
    touchJump_ = false
    coyoteTimer_ = 0
    jumpBufferTimer_ = 0
    particles_ = {}
    platforms_ = {}
    pickups_ = {}
    uiButtons_ = {}
end

local function StartNormalRun()
    activeMode_ = "normal"
    challengeCompleted_ = false
    challengeRewardDoubleByAd_ = false
    DIFFICULTY = DIFFICULTY_TABLE[selectedDifficultyKey_]
    ResetGame()
end

local function WatchAdForChallengeChance()
    if challengeAdExtraLeft_ <= 0 then
        ShowMessage("今日广告额外挑战次数已达上限")
        return
    end
    challengeAdExtraLeft_ = challengeAdExtraLeft_ - 1
    challengeRunsLeft_ = challengeRunsLeft_ + 1
    ShowMessage("广告观看完成：60秒挑战次数+1")
end

local function WatchAdForDoubleChallengeReward()
    if activeMode_ ~= "challenge" or not settled_ then
        ShowMessage("仅挑战结算后可领取广告双倍")
        return
    end
    if challengeRewardDoubleByAd_ then
        ShowMessage("本次奖励已经双倍")
        return
    end
    if challengeRewardAdLeft_ <= 0 then
        ShowMessage("今日广告双倍奖励次数已用完")
        return
    end
    challengeRewardAdLeft_ = challengeRewardAdLeft_ - 1
    challengeRewardDoubleByAd_ = true
    diamonds_ = diamonds_ + settlementDiamonds_
    settlementDiamonds_ = settlementDiamonds_ * 2
    settlementNote_ = "广告双倍已领取：本次挑战奖励翻倍"
    ShowMessage("广告观看完成：挑战奖励已双倍")
end

local function StartChallengeRun()
    if challengeRunsLeft_ <= 0 then
        ShowMessage("今日钻石挑战次数已用完")
        return
    end
    challengeRunsLeft_ = challengeRunsLeft_ - 1
    activeMode_ = "challenge"
    challengeCompleted_ = false
    challengeRewardDoubleByAd_ = false
    DIFFICULTY = { name = "钻石挑战", speed = 1.00, damage = 1.00, scoreMul = 0.00, startOffset = 0, diamondMul = 1.00, platformScore = 0 }
    ResetGame()
    ShowMessage("60秒钻石挑战开始：活到60秒钻石翻倍")
end

local function CollectPickup(index)
    local item = pickups_[index]
    if item == nil then return end
    local stage = GetStageConfig()
    local resourceBuff = 1.0
    if pickupResourceDoubleTimer_ > 0 then resourceBuff = resourceBuff * 2.0 end
    if autoResourceDoubleTimer_ > 0 then resourceBuff = resourceBuff * 2.0 end
    local valueMul = stage.resource * milestoneBuff_ * GetResourceUpgradeMultiplier() * resourceBuff

    if item.kind == "coin" then
        local value = math.max(1, math.floor(PICKUP_VALUE.coin * valueMul))
        coins_ = coins_ + value
        runCoins_ = runCoins_ + value
        collectPulse_ = 0.25
        SpawnParticle(item.x, item.y, { 255, 210, 75 }, 10)
    elseif item.kind == "diamond" then
        local challengeValueBoost = activeMode_ == "challenge" and 2.0 or 1.0
        local value = math.max(1, math.floor(PICKUP_VALUE.diamond * valueMul * DIFFICULTY.diamondMul * challengeValueBoost))
        diamonds_ = diamonds_ + value
        runDiamonds_ = runDiamonds_ + value
        collectPulse_ = 0.25
        SpawnParticle(item.x, item.y, { 95, 220, 255 }, 12)
    elseif item.kind == "shield" then
        player_.shield = math.max(player_.shield, PICKUP_VALUE.shieldDuration)
        SpawnParticle(item.x, item.y, { 255, 230, 95 }, 12)
    elseif item.kind == "revive" then
        player_.revive = player_.revive + 1
        SpawnParticle(item.x, item.y, { 190, 110, 255 }, 14)
    elseif item.kind == "heal" then
        player_.hp = math.min(player_.maxHp, player_.hp + player_.maxHp * PICKUP_VALUE.healRate)
        SpawnParticle(item.x, item.y, { 90, 255, 140 }, 12)
    elseif item.kind == "strongHeal" then
        player_.hp = math.min(player_.maxHp, player_.hp + player_.maxHp * PICKUP_VALUE.strongHealRate)
        SpawnParticle(item.x, item.y, { 90, 255, 180 }, 16)
    elseif item.kind == "strongShield" then
        player_.shield = math.max(player_.shield, PICKUP_VALUE.strongShieldDuration)
        SpawnParticle(item.x, item.y, { 255, 240, 140 }, 16)
    elseif item.kind == "adrenaline" then
        player_.maxHp = player_.maxHp * (1 + PICKUP_VALUE.adrenalineMaxHpRate)
        player_.hp = math.min(player_.maxHp, player_.hp + player_.maxHp * PICKUP_VALUE.adrenalineHealRate)
        SpawnParticle(item.x, item.y, { 255, 100, 100 }, 18)
    elseif item.kind == "double" then
        pickupResourceDoubleTimer_ = math.max(pickupResourceDoubleTimer_, 10.0)
        milestoneBuff_ = milestoneBuff_ + 0.15
        milestoneText_ = "双倍卡：10秒资源翻倍"
        milestoneTimer_ = 1.2
    elseif item.kind == "magnet" then
        milestoneText_ = "磁铁：附近资源被吸附"
        milestoneTimer_ = 1.2
        for _, other in ipairs(pickups_) do
            local dx = other.x - player_.x
            local dy = other.y - player_.y
            if dx * dx + dy * dy < 220 * 220 then
                other.vy = -260
            end
        end
    end

    pickupsCollected_ = pickupsCollected_ + 1
    table.remove(pickups_, index)
end

local function ActivatePlatform(platform)
    if platform.touched then return end
    platform.touched = true

    local stage = GetStageConfig()
    AddScore(DIFFICULTY.platformScore or PLATFORM_BASE_SCORE[platform.type] or 2)

    local damageMul = stage.damage * DIFFICULTY.damage

    if platform.type == "spike" then
        Damage(18 * damageMul, "荆棘板")
    elseif platform.type == "void" then
        platform.timer = stage.voidDisappearTime
        milestoneText_ = "虚空板开始消失"
        milestoneTimer_ = 0.8
    elseif platform.type == "explosive" then
        platform.warning = stage.explosionWarningTime
        milestoneText_ = "爆炸板警告！"
        milestoneTimer_ = 0.8
    elseif platform.type == "bounce" then
        player_.vy = CONFIG.JumpSpeed * math.sqrt(GetWeightMultiplier()) * stage.bounceMultiplier
        SpawnParticle(player_.x, player_.y + player_.radius, { 90, 210, 255 }, 12)
    elseif platform.type == "blink" then
        player_.y = math.max(90, player_.y - GetPlatformTuning().gap)
        SpawnParticle(player_.x, player_.y, { 255, 100, 220 }, 16)
    elseif platform.type == "teleport" then
        player_.x = layout_.w - player_.x
        SpawnParticle(player_.x, player_.y, { 80, 255, 220 }, 16)
    end
end

local function UpdateInput(dt)
    local move = 0
    if input:GetKeyDown(KEY_A) or input:GetKeyDown(KEY_LEFT) or touchLeft_ then
        move = move - 1
    end
    if input:GetKeyDown(KEY_D) or input:GetKeyDown(KEY_RIGHT) or touchRight_ then
        move = move + 1
    end

    if move ~= 0 then
        player_.vx = player_.vx + move * CONFIG.MoveAccel * dt
    else
        player_.vx = player_.vx * (CONFIG.Friction ^ (dt * 60))
    end

    player_.vx = Clamp(player_.vx, -CONFIG.MoveSpeed, CONFIG.MoveSpeed)

    local jumpPressed = input:GetKeyPress(KEY_SPACE) or input:GetKeyPress(KEY_W) or input:GetKeyPress(KEY_UP) or touchJump_
    if jumpPressed then
        jumpBufferTimer_ = CONFIG.JumpBufferTime
    end
    if jumpBufferTimer_ > 0 and (player_.onPlatform or coyoteTimer_ > 0) then
        player_.vy = CONFIG.JumpSpeed * math.sqrt(GetWeightMultiplier())
        player_.onPlatform = false
        coyoteTimer_ = 0
        jumpBufferTimer_ = 0
    end
    touchJump_ = false
end

local function UpdatePlayer(dt)
    local wasOnPlatform = player_.onPlatform
    player_.onPlatform = false
    local oldY = player_.y

    if jumpBufferTimer_ > 0 then jumpBufferTimer_ = math.max(0, jumpBufferTimer_ - dt) end
    if wasOnPlatform then coyoteTimer_ = CONFIG.CoyoteTime else coyoteTimer_ = math.max(0, coyoteTimer_ - dt) end

    player_.vy = player_.vy + CONFIG.Gravity * GetWeightMultiplier() * dt
    player_.vy = math.min(player_.vy, CONFIG.MaxFallSpeed)
    maxFallSpeedSeen_ = math.max(maxFallSpeedSeen_, player_.vy)
    player_.x = player_.x + player_.vx * dt
    player_.y = player_.y + player_.vy * dt

    if player_.x < -player_.radius then player_.x = layout_.w + player_.radius end
    if player_.x > layout_.w + player_.radius then player_.x = -player_.radius end

    for _, p in ipairs(platforms_) do
        local platformTop = p.y - p.h * 0.5
        local wasAbove = oldY + player_.radius <= platformTop + 8
        local nowTouch = player_.y + player_.radius >= platformTop and oldY + player_.radius <= platformTop + 8
        local inX = math.abs(player_.x - p.x) <= p.w * 0.5 + player_.radius * 0.65
        local canCollide = p.type ~= "void" or p.timer <= 0
        if player_.vy >= 0 and wasAbove and nowTouch and inX and canCollide then
            player_.y = platformTop - player_.radius
            player_.vy = 0
            player_.onPlatform = true
            platformLandings_ = platformLandings_ + 1
            ActivatePlatform(p)
        end
    end

    if player_.y - player_.radius < 4 then
        topDamageTimer_ = topDamageTimer_ + dt
        player_.y = player_.radius + 4
        player_.vy = math.max(player_.vy, 60)
        if topDamageTimer_ >= 0.1 then
            topDamageTimer_ = topDamageTimer_ - 0.1
            Damage(player_.maxHp * CONFIG.TopPenaltyPerSecond * 0.1, "触顶惩罚")
        end
    else
        topDamageTimer_ = 0
    end

    if player_.y - player_.radius > layout_.h + 40 then
        Damage(player_.hp + 1, "坠落出屏幕底部")
    end
end

local function UpdatePlatforms(dt)
    local stage = GetStageConfig()
    local modeSpeed = activeMode_ == "challenge" and GetChallengeSpeedMultiplier() or stage.speed
    local speed = CONFIG.PlatformBaseSpeed * modeSpeed * DIFFICULTY.speed * GetSlowMultiplier()

    for i = #platforms_, 1, -1 do
        local p = platforms_[i]
        p.y = p.y - speed * dt

        if p.type == "void" and p.timer > 0 then
            p.timer = p.timer - dt
        end
        if p.type == "explosive" and p.warning > 0 then
            p.warning = p.warning - dt
            if p.warning <= 0 then
                local dx = math.abs(player_.x - p.x)
                local dy = math.abs(player_.y - p.y)
                if dx < p.w * 0.65 and dy < 80 then
                    Damage(50 * stage.damage * DIFFICULTY.damage, "爆炸板")
                end
                SpawnParticle(p.x, p.y, { 255, 130, 35 }, 24)
            end
        end

        if p.y + p.h < -50 then
            table.remove(platforms_, i)
        end
    end

    table.sort(platforms_, function(a, b) return a.y < b.y end)
    local maxY = 0
    for _, p in ipairs(platforms_) do
        if p.y > maxY then maxY = p.y end
    end
    local tuning = GetPlatformTuning()
    while #platforms_ < tuning.count do
        maxY = math.max(maxY + tuning.gap, layout_.h + tuning.gap)
        CreatePlatform(maxY, nil)
    end
end

local function UpdatePickups(dt)
    local stage = GetStageConfig()
    local modeSpeed = activeMode_ == "challenge" and GetChallengeSpeedMultiplier() or stage.speed
    local speed = CONFIG.PlatformBaseSpeed * modeSpeed * DIFFICULTY.speed * GetSlowMultiplier()
    for i = #pickups_, 1, -1 do
        local item = pickups_[i]
        item.y = item.y - speed * dt + item.vy * dt
        item.life = item.life - dt
        item.vy = item.vy * (0.82 ^ (dt * 60))

        local dx = item.x - player_.x
        local dy = item.y - player_.y
        if dx * dx + dy * dy < (player_.radius + 22) * (player_.radius + 22) then
            CollectPickup(i)
        elseif item.y < -80 or item.life <= 0 then
            table.remove(pickups_, i)
        end
    end
end

local function UpdateParticles(dt)
    for i = #particles_, 1, -1 do
        local p = particles_[i]
        p.life = p.life - dt
        p.x = p.x + p.vx * dt
        p.y = p.y + p.vy * dt
        p.vy = p.vy + 420 * dt
        if p.life <= 0 then
            table.remove(particles_, i)
        end
    end
end

local function UpdateScore(dt)
    local basePerSecond = 1 + math.floor(runTime_ / 15)
    AddScore(basePerSecond * dt)

    local stageIndex = math.floor(runTime_ / 30)
    if stageIndex > lastStageBonus_ and stageIndex > 0 then
        lastStageBonus_ = stageIndex
        scoreFloat_ = scoreFloat_ * 1.5
        score_ = math.floor(scoreFloat_)
        milestoneText_ = "阶段奖励：当前积分 +50%!"
        milestoneTimer_ = 1.4
    end
end

local function UpdateGame(dt)
    runTime_ = runTime_ + dt
    UpdateInput(dt)
    UpdatePlayer(dt)
    UpdatePlatforms(dt)
    UpdatePickups(dt)
    UpdateParticles(dt)
    UpdateScore(dt)

    if activeMode_ == "challenge" and runTime_ >= 60 then
        FinishChallengeSuccess()
    end

    if runTime_ >= nextAutoBuffTime_ then
        nextAutoBuffTime_ = nextAutoBuffTime_ + 30
        if runHasSuperDouble_ then autoResourceDoubleTimer_ = math.max(autoResourceDoubleTimer_, 5.0) end
        if runHasScoreDouble_ then autoScoreDoubleTimer_ = math.max(autoScoreDoubleTimer_, 5.0) end
    end

    if player_.shield > 0 then player_.shield = math.max(0, player_.shield - dt) end
    if pickupResourceDoubleTimer_ > 0 then pickupResourceDoubleTimer_ = math.max(0, pickupResourceDoubleTimer_ - dt) end
    if autoResourceDoubleTimer_ > 0 then autoResourceDoubleTimer_ = math.max(0, autoResourceDoubleTimer_ - dt) end
    if autoScoreDoubleTimer_ > 0 then autoScoreDoubleTimer_ = math.max(0, autoScoreDoubleTimer_ - dt) end
    if damageFlash_ > 0 then damageFlash_ = math.max(0, damageFlash_ - dt) end
    if collectPulse_ > 0 then collectPulse_ = math.max(0, collectPulse_ - dt) end
    if milestoneTimer_ > 0 then milestoneTimer_ = math.max(0, milestoneTimer_ - dt) end
end

local function DrawText(vg, x, y, text, size, color, align)
    if not fontReady_ then return end
    nvgFontFace(vg, "sans")
    nvgFontSize(vg, size)
    nvgTextAlign(vg, align or (NVG_ALIGN_LEFT + NVG_ALIGN_TOP))
    nvgFillColor(vg, nvgRGBA(color[1], color[2], color[3], color[4] or 255))
    nvgText(vg, x, y, text, nil)
end

local function DrawBackground(vg, w, h)
    local bg = nvgLinearGradient(vg, 0, 0, 0, h, nvgRGBA(24, 30, 58, 255), nvgRGBA(12, 12, 26, 255))
    nvgBeginPath(vg)
    nvgRect(vg, 0, 0, w, h)
    nvgFillPaint(vg, bg)
    nvgFill(vg)

    for i = 1, 28 do
        local x = (i * 73 + time_ * 18) % (w + 80) - 40
        local y = (i * 47 + math.sin(time_ + i) * 12) % h
        nvgBeginPath(vg)
        nvgCircle(vg, x, y, 1.2 + (i % 3))
        nvgFillColor(vg, nvgRGBA(105, 125, 210, 70))
        nvgFill(vg)
    end
end

local function DrawPlatform(vg, p)
    local color = PLATFORM_COLORS[p.type] or PLATFORM_COLORS.normal
    local alpha = 255
    if p.type == "void" and p.timer > 0 then
        alpha = math.floor(80 + math.sin(time_ * 26) * 45)
    end
    if p.type == "explosive" and p.warning > 0 then
        color = { 255, math.floor(60 + math.sin(time_ * 30) * 40), 40 }
    end

    local x = p.x - p.w * 0.5
    local y = p.y - p.h * 0.5
    nvgBeginPath(vg)
    nvgRoundedRect(vg, x + 4, y + 5, p.w, p.h, 8)
    nvgFillColor(vg, nvgRGBA(0, 0, 0, 80))
    nvgFill(vg)

    local grad = nvgLinearGradient(vg, x, y, x, y + p.h, nvgRGBA(color[1] + 15, color[2] + 15, color[3] + 15, alpha), nvgRGBA(color[1] * 0.65, color[2] * 0.65, color[3] * 0.65, alpha))
    nvgBeginPath(vg)
    nvgRoundedRect(vg, x, y, p.w, p.h, 8)
    nvgFillPaint(vg, grad)
    nvgFill(vg)

    if p.type == "spike" then
        local count = math.max(3, math.floor(p.w / 24))
        for i = 1, count do
            local sx = x + i * p.w / (count + 1)
            nvgBeginPath(vg)
            nvgMoveTo(vg, sx - 8, y)
            nvgLineTo(vg, sx, y - 16)
            nvgLineTo(vg, sx + 8, y)
            nvgClosePath(vg)
            nvgFillColor(vg, nvgRGBA(255, 235, 235, 235))
            nvgFill(vg)
        end
    elseif p.type == "bounce" then
        DrawText(vg, p.x, y - 22, "弹", 18, { 210, 245, 255, 230 }, NVG_ALIGN_CENTER + NVG_ALIGN_TOP)
    elseif p.type == "blink" then
        DrawText(vg, p.x, y - 22, "闪", 18, { 255, 210, 245, 230 }, NVG_ALIGN_CENTER + NVG_ALIGN_TOP)
    elseif p.type == "teleport" then
        DrawText(vg, p.x, y - 22, "传", 18, { 190, 255, 245, 230 }, NVG_ALIGN_CENTER + NVG_ALIGN_TOP)
    end
end

local function DrawPickup(vg, item)
    local pulse = 1 + math.sin(time_ * 8) * 0.12
    local r = 12 * pulse
    local color = { 255, 215, 80 }
    local label = "金"
    if item.kind == "diamond" then color = { 90, 225, 255 }; label = "钻"
    elseif item.kind == "shield" then color = { 255, 230, 95 }; label = "盾"
    elseif item.kind == "revive" then color = { 190, 115, 255 }; label = "活"
    elseif item.kind == "heal" or item.kind == "strongHeal" then color = { 90, 255, 145 }; label = "+"
    elseif item.kind == "strongShield" then color = { 255, 240, 140 }; label = "强"
    elseif item.kind == "adrenaline" then color = { 255, 105, 105 }; label = "肾"
    elseif item.kind == "double" then color = { 255, 165, 70 }; label = "2"
    elseif item.kind == "magnet" then color = { 255, 110, 210 }; label = "磁"
    end

    nvgBeginPath(vg)
    nvgCircle(vg, item.x, item.y, r)
    nvgFillColor(vg, nvgRGBA(color[1], color[2], color[3], 235))
    nvgFill(vg)
    DrawText(vg, item.x, item.y - 8, label, 15, { 30, 30, 35, 255 }, NVG_ALIGN_CENTER + NVG_ALIGN_TOP)
end

local function DrawPlayer(vg)
    local glow = player_.shield > 0 and (18 + math.sin(time_ * 18) * 8) or 0
    if glow > 0 then
        nvgBeginPath(vg)
        nvgCircle(vg, player_.x, player_.y, player_.radius + glow)
        nvgFillColor(vg, nvgRGBA(255, 220, 75, 75))
        nvgFill(vg)
    end

    nvgBeginPath(vg)
    nvgCircle(vg, player_.x + 4, player_.y + 6, player_.radius)
    nvgFillColor(vg, nvgRGBA(0, 0, 0, 80))
    nvgFill(vg)

    local grad = nvgRadialGradient(vg, player_.x - 8, player_.y - 10, 3, player_.radius + 8, nvgRGBA(118, 190, 255, 255), nvgRGBA(42, 95, 220, 255))
    nvgBeginPath(vg)
    nvgCircle(vg, player_.x, player_.y, player_.radius)
    nvgFillPaint(vg, grad)
    nvgFill(vg)

    nvgBeginPath(vg)
    nvgCircle(vg, player_.x - 6, player_.y - 5, 4)
    nvgCircle(vg, player_.x + 7, player_.y - 5, 4)
    nvgFillColor(vg, nvgRGBA(255, 255, 255, 255))
    nvgFill(vg)

    nvgBeginPath(vg)
    nvgCircle(vg, player_.x - 5, player_.y - 4, 2)
    nvgCircle(vg, player_.x + 8, player_.y - 4, 2)
    nvgFillColor(vg, nvgRGBA(15, 18, 35, 255))
    nvgFill(vg)
end

local function DrawParticles(vg)
    for _, p in ipairs(particles_) do
        local alpha = Clamp((p.life / p.maxLife) * 255, 0, 255)
        nvgBeginPath(vg)
        nvgCircle(vg, p.x, p.y, 3.5)
        nvgFillColor(vg, nvgRGBA(p.color[1], p.color[2], p.color[3], alpha))
        nvgFill(vg)
    end
end

local function DrawHud(vg, w, h)
    local hpRate = Clamp(player_.hp / player_.maxHp, 0, 1)
    nvgBeginPath(vg)
    nvgRoundedRect(vg, 18, 18, 210, 22, 11)
    nvgFillColor(vg, nvgRGBA(40, 45, 70, 220))
    nvgFill(vg)
    nvgBeginPath(vg)
    nvgRoundedRect(vg, 21, 21, 204 * hpRate, 16, 8)
    local hpColor = hpRate > 0.45 and nvgRGBA(75, 230, 120, 255) or nvgRGBA(250, 75, 75, 255)
    if player_.shield > 0 and math.sin(time_ * 18) > 0 then hpColor = nvgRGBA(255, 220, 80, 255) end
    nvgFillColor(vg, hpColor)
    nvgFill(vg)
    DrawText(vg, 123, 21, string.format("HP %.0f/%.0f", player_.hp, player_.maxHp), 14, { 255, 255, 255, 240 }, NVG_ALIGN_CENTER + NVG_ALIGN_TOP)

    DrawText(vg, 18, 48, string.format("本局已收集：金币x%d  钻石x%d", runCoins_, runDiamonds_), 14, { 210, 220, 255, 220 }, NVG_ALIGN_LEFT + NVG_ALIGN_TOP)
    DrawText(vg, w - 18, 18, "积分 " .. tostring(score_), 32, { 255, 255, 255, 255 }, NVG_ALIGN_RIGHT + NVG_ALIGN_TOP)

    local pulse = 1 + collectPulse_ * 1.8
    DrawText(vg, w * 0.5, 18, string.format("金币 %d    钻石 %d", coins_, diamonds_), 18 * pulse, { 255, 235, 145, 255 }, NVG_ALIGN_CENTER + NVG_ALIGN_TOP)
    local modeText = activeMode_ == "challenge" and string.format("钻石挑战 %.1f/60s  速度x%.2f", runTime_, GetChallengeSpeedMultiplier()) or string.format("时间 %.1fs  阶段 %.0fs+  收益x%.1f", runTime_, CurrentStageTime(), milestoneBuff_)
    DrawText(vg, w * 0.5, 46, modeText, 14, { 180, 200, 255, 220 }, NVG_ALIGN_CENTER + NVG_ALIGN_TOP)

    if milestoneTimer_ > 0 then
        local alpha = math.floor(255 * Clamp(milestoneTimer_ / 0.45, 0, 1))
        DrawText(vg, w * 0.5, h * 0.30 - (1.5 - milestoneTimer_) * 20, milestoneText_, 28, { 255, 235, 120, alpha }, NVG_ALIGN_CENTER + NVG_ALIGN_TOP)
    end

    if tuningPanel_ then
        local tuning = GetPlatformTuning()
        local panelW = 260
        local panelH = 86
        local px = w - panelW - 18
        local py = 72
        nvgBeginPath(vg)
        nvgRoundedRect(vg, px, py, panelW, panelH, 12)
        nvgFillColor(vg, nvgRGBA(10, 14, 28, 150))
        nvgFill(vg)
        DrawText(vg, px + 12, py + 8, "调优监控", 14, { 255, 235, 145, 235 }, NVG_ALIGN_LEFT + NVG_ALIGN_TOP)
        DrawText(vg, px + 12, py + 28, string.format("落板%d  收集%d  受伤%.0f", platformLandings_, pickupsCollected_, damageTakenTotal_), 12, { 210, 225, 255, 220 }, NVG_ALIGN_LEFT + NVG_ALIGN_TOP)
        DrawText(vg, px + 12, py + 46, string.format("最大下落%.0f/%.0f  间距%.0f", maxFallSpeedSeen_, CONFIG.MaxFallSpeed, tuning.gap), 12, { 210, 225, 255, 220 }, NVG_ALIGN_LEFT + NVG_ALIGN_TOP)
        DrawText(vg, px + 12, py + 64, string.format("板数%d  宽%d-%d", tuning.count, tuning.widthMin, tuning.widthMax), 12, { 210, 225, 255, 220 }, NVG_ALIGN_LEFT + NVG_ALIGN_TOP)
    end

    local btnAlpha = 95
    nvgBeginPath(vg)
    nvgRoundedRect(vg, 24, h - 86, 58, 54, 16)
    nvgRoundedRect(vg, 92, h - 86, 58, 54, 16)
    nvgFillColor(vg, nvgRGBA(255, 255, 255, btnAlpha))
    nvgFill(vg)
    DrawText(vg, 53, h - 75, "◀", 28, { 20, 25, 45, 220 }, NVG_ALIGN_CENTER + NVG_ALIGN_TOP)
    DrawText(vg, 121, h - 75, "▶", 28, { 20, 25, 45, 220 }, NVG_ALIGN_CENTER + NVG_ALIGN_TOP)

    nvgBeginPath(vg)
    nvgRoundedRect(vg, w - 92, h - 92, 68, 62, 18)
    nvgFillColor(vg, nvgRGBA(255, 255, 255, btnAlpha))
    nvgFill(vg)
    DrawText(vg, w - 58, h - 80, "▲", 30, { 20, 25, 45, 220 }, NVG_ALIGN_CENTER + NVG_ALIGN_TOP)
end

local function DrawButton(vg, b, variant)
    local color = { 76, 132, 245 }
    if variant == "green" then color = { 70, 190, 120 }
    elseif variant == "orange" then color = { 235, 150, 60 }
    elseif variant == "purple" then color = { 155, 105, 235 }
    elseif variant == "disabled" then color = { 80, 85, 105 }
    end

    nvgBeginPath(vg)
    nvgRoundedRect(vg, b.x + 3, b.y + 4, b.w, b.h, 12)
    nvgFillColor(vg, nvgRGBA(0, 0, 0, 70))
    nvgFill(vg)
    nvgBeginPath(vg)
    nvgRoundedRect(vg, b.x, b.y, b.w, b.h, 12)
    nvgFillColor(vg, nvgRGBA(color[1], color[2], color[3], b.enabled and 235 or 120))
    nvgFill(vg)
    DrawText(vg, b.x + b.w * 0.5, b.y + 10, b.label, 16, { 255, 255, 255, b.enabled and 255 or 140 }, NVG_ALIGN_CENTER + NVG_ALIGN_TOP)
end

local function DrawPanel(vg, x, y, w, h, title)
    nvgBeginPath(vg)
    nvgRoundedRect(vg, x, y, w, h, 18)
    nvgFillColor(vg, nvgRGBA(20, 24, 45, 218))
    nvgFill(vg)
    nvgBeginPath(vg)
    nvgRoundedRect(vg, x, y, w, h, 18)
    nvgStrokeColor(vg, nvgRGBA(110, 140, 230, 90))
    nvgStrokeWidth(vg, 1.5)
    nvgStroke(vg)
    DrawText(vg, x + 18, y + 14, title, 20, { 255, 255, 255, 245 }, NVG_ALIGN_LEFT + NVG_ALIGN_TOP)
end

local function DrawHeader(vg, w)
    DrawText(vg, w * 0.5, 22, "坠落吧！小球", 38, { 255, 255, 255, 255 }, NVG_ALIGN_CENTER + NVG_ALIGN_TOP)
    DrawText(vg, w * 0.5, 68, "是男人就下100层", 16, { 185, 210, 255, 230 }, NVG_ALIGN_CENTER + NVG_ALIGN_TOP)
    DrawText(vg, w - 24, 22, string.format("金币 %d   钻石 %d", coins_, diamonds_), 18, { 255, 235, 145, 255 }, NVG_ALIGN_RIGHT + NVG_ALIGN_TOP)
end

local function DrawBackButton(vg)
    AddButton("back", 24, 24, 86, 36, "返回", function() GoMenuPage("home") end, true)
    DrawButton(vg, uiButtons_[#uiButtons_], nil)
end

local function DrawHomeMenu(vg, w, h)
    DrawHeader(vg, w)

    local centerW = math.min(420, w * 0.42)
    local centerX = (w - centerW) * 0.5
    local startY = h * 0.30
    local bigH = 64

    AddButton("go_start", centerX, startY, centerW, bigH, "开始游戏", function() GoMenuPage("difficulty") end, true)
    DrawButton(vg, uiButtons_[#uiButtons_], "green")
    AddButton("go_upgrades", centerX, startY + 84, centerW, bigH, "属性升级", function() GoMenuPage("upgrades") end, true)
    DrawButton(vg, uiButtons_[#uiButtons_], "orange")
    AddButton("go_shop", centerX, startY + 168, centerW, bigH, "商店", function() GoMenuPage("shop") end, true)
    DrawButton(vg, uiButtons_[#uiButtons_], "purple")

    local introW = centerW
    local introY = startY + 252
    DrawPanel(vg, centerX, introY, introW, 118, "玩法介绍")
    DrawText(vg, centerX + 18, introY + 52, "玩法介绍内容待填充", 16, { 190, 205, 235, 210 }, NVG_ALIGN_LEFT + NVG_ALIGN_TOP)

    local sideW = math.min(230, w * 0.22)
    local leftX = 24
    local sideY = h * 0.38
    AddButton("challenge", leftX, sideY, sideW, 58, "60秒钻石挑战", StartChallengeRun, challengeRunsLeft_ > 0)
    DrawButton(vg, uiButtons_[#uiButtons_], challengeRunsLeft_ > 0 and "purple" or "disabled")
    DrawText(vg, leftX + sideW * 0.5, sideY + 68, "今日剩余 " .. challengeRunsLeft_ .. " 次", 14, { 210, 225, 255, 220 }, NVG_ALIGN_CENTER + NVG_ALIGN_TOP)
    AddButton("ad_challenge", leftX, sideY + 96, sideW, 42, "看广告+1次", WatchAdForChallengeChance, challengeAdExtraLeft_ > 0)
    DrawButton(vg, uiButtons_[#uiButtons_], challengeAdExtraLeft_ > 0 and "orange" or "disabled")
    DrawText(vg, leftX + sideW * 0.5, sideY + 144, "广告额外 " .. challengeAdExtraLeft_ .. "/3", 13, { 255, 225, 160, 220 }, NVG_ALIGN_CENTER + NVG_ALIGN_TOP)

    local rightX = w - sideW - 24
    local signReward = SIGN_REWARDS[signDay_]
    AddButton("sign", rightX, sideY, sideW, 44, signedToday_ and "已签到" or "签到", ClaimSignReward, not signedToday_)
    DrawButton(vg, uiButtons_[#uiButtons_], signedToday_ and "disabled" or "green")
    DrawText(vg, rightX + sideW * 0.5, sideY + 52, signedToday_ and "明天再来" or string.format("第%d天 +%d金 +%d钻", signDay_, signReward.coins, signReward.diamonds), 13, { 210, 225, 255, 220 }, NVG_ALIGN_CENTER + NVG_ALIGN_TOP)
    AddButton("bag", rightX, sideY + 92, sideW, 44, "背包", function() GoMenuPage("bag") end, true)
    DrawButton(vg, uiButtons_[#uiButtons_], nil)

    DrawText(vg, w * 0.5, h - 44, "按 T 开关局内调优监控", 14, { 170, 190, 225, 180 }, NVG_ALIGN_CENTER + NVG_ALIGN_TOP)
end

local function DrawDifficultyMenu(vg, w, h)
    DrawHeader(vg, w)
    DrawBackButton(vg)
    local panelW = math.min(560, w - 80)
    local x = (w - panelW) * 0.5
    local y = 128
    DrawPanel(vg, x, y, panelW, h - y - 48, "选择难度")
    local by = y + 58
    for _, key in ipairs(DIFFICULTY_ORDER) do
        local diff = DIFFICULTY_TABLE[key]
        local selected = key == selectedDifficultyKey_
        local label = string.format("%s%s   速度x%.2f  伤害x%.2f  积分x%.1f", selected and "✓ " or "", diff.name, diff.speed, diff.damage, diff.scoreMul)
        AddButton("start_diff_" .. key, x + 28, by, panelW - 56, 48, label, function()
            SetDifficulty(key)
            StartNormalRun()
        end, true)
        DrawButton(vg, uiButtons_[#uiButtons_], selected and "orange" or "green")
        DrawText(vg, x + 42, by + 54, "最高分 " .. highScoresByDifficulty_[key], 13, { 190, 205, 235, 210 }, NVG_ALIGN_LEFT + NVG_ALIGN_TOP)
        by = by + 78
    end
end

local function DrawUpgradesMenu(vg, w, h)
    DrawHeader(vg, w)
    DrawBackButton(vg)
    local panelW = math.min(680, w - 80)
    local x = (w - panelW) * 0.5
    local y = 118
    DrawPanel(vg, x, y, panelW, h - y - 48, "属性升级")
    local by = y + 58
    for _, key in ipairs(UPGRADE_ORDER) do
        local cfg = UPGRADE_CONFIG[key]
        local cost = GetUpgradeCost(key)
        DrawText(vg, x + 28, by, string.format("%s Lv.%d", cfg.name, upgrades_[key]), 18, { 255, 255, 255, 245 }, NVG_ALIGN_LEFT + NVG_ALIGN_TOP)
        DrawText(vg, x + 28, by + 24, cfg.valueText .. " / 花费 " .. cost .. " 金币", 14, { 190, 205, 235, 220 }, NVG_ALIGN_LEFT + NVG_ALIGN_TOP)
        AddButton("up_" .. key, x + panelW - 128, by + 8, 92, 36, "升级", function() BuyUpgrade(key) end, coins_ >= cost)
        DrawButton(vg, uiButtons_[#uiButtons_], coins_ >= cost and "green" or "disabled")
        by = by + 72
    end
    DrawText(vg, x + 28, h - 88, string.format("当前加成：生命x%.2f  减速%.0f%%  资源x%.1f  手感：缓冲%.0fms/土狼%.0fms", GetHpUpgradeMultiplier(), (1 - GetSlowMultiplier()) * 100, GetResourceUpgradeMultiplier(), CONFIG.JumpBufferTime * 1000, CONFIG.CoyoteTime * 1000), 14, { 255, 235, 145, 235 }, NVG_ALIGN_LEFT + NVG_ALIGN_TOP)
end

local function DrawShopMenu(vg, w, h)
    DrawHeader(vg, w)
    DrawBackButton(vg)
    local panelW = math.min(780, w - 80)
    local x = (w - panelW) * 0.5
    local y = 112
    DrawPanel(vg, x, y, panelW, h - y - 44, "商店")
    local by = y + 54
    AddButton("exchange", x + 28, by, 220, 40, "15钻石 → 50金币", ExchangeDiamonds, diamonds_ >= 15)
    DrawButton(vg, uiButtons_[#uiButtons_], diamonds_ >= 15 and "orange" or "disabled")
    by = by + 62
    for _, key in ipairs(SHOP_ORDER) do
        local cfg = SHOP_CONFIG[key]
        DrawText(vg, x + 28, by, cfg.name .. "  库存" .. inventory_[key], 17, { 255, 255, 255, 245 }, NVG_ALIGN_LEFT + NVG_ALIGN_TOP)
        DrawText(vg, x + 28, by + 24, cfg.desc, 13, { 190, 205, 235, 220 }, NVG_ALIGN_LEFT + NVG_ALIGN_TOP)
        AddButton("buyc_" .. key, x + panelW - 238, by + 4, 68, 34, cfg.coinCost .. "金", function() BuyShopItem(key, false) end, coins_ >= cfg.coinCost)
        DrawButton(vg, uiButtons_[#uiButtons_], coins_ >= cfg.coinCost and nil or "disabled")
        AddButton("buyd_" .. key, x + panelW - 158, by + 4, 68, 34, cfg.diamondCost .. "钻", function() BuyShopItem(key, true) end, diamonds_ >= cfg.diamondCost)
        DrawButton(vg, uiButtons_[#uiButtons_], diamonds_ >= cfg.diamondCost and "purple" or "disabled")
        by = by + 66
    end
end

local function DrawBagMenu(vg, w, h)
    DrawHeader(vg, w)
    DrawBackButton(vg)
    local panelW = math.min(640, w - 80)
    local x = (w - panelW) * 0.5
    local y = 126
    DrawPanel(vg, x, y, panelW, h - y - 52, "背包")
    local by = y + 62
    for _, key in ipairs(SHOP_ORDER) do
        local cfg = SHOP_CONFIG[key]
        DrawText(vg, x + 28, by, cfg.name .. "  库存" .. inventory_[key], 18, { 255, 255, 255, 245 }, NVG_ALIGN_LEFT + NVG_ALIGN_TOP)
        DrawText(vg, x + 28, by + 24, cfg.desc, 13, { 190, 205, 235, 220 }, NVG_ALIGN_LEFT + NVG_ALIGN_TOP)
        AddButton("load_" .. key, x + panelW - 130, by + 6, 94, 36, loadout_[key] and "已勾选" or "勾选", function() ToggleLoadout(key) end, inventory_[key] > 0 or loadout_[key])
        DrawButton(vg, uiButtons_[#uiButtons_], loadout_[key] and "green" or nil)
        by = by + 76
    end
end

local function DrawMainMenu(vg, w, h)
    ClearButtons()
    if menuPage_ == "difficulty" then
        DrawDifficultyMenu(vg, w, h)
    elseif menuPage_ == "upgrades" then
        DrawUpgradesMenu(vg, w, h)
    elseif menuPage_ == "shop" then
        DrawShopMenu(vg, w, h)
    elseif menuPage_ == "bag" then
        DrawBagMenu(vg, w, h)
    else
        DrawHomeMenu(vg, w, h)
    end

    if uiMessageTimer_ > 0 then
        DrawText(vg, w * 0.5, h - 42, uiMessage_, 20, { 255, 235, 120, math.floor(255 * Clamp(uiMessageTimer_ / 0.4, 0, 1)) }, NVG_ALIGN_CENTER + NVG_ALIGN_TOP)
    end
end

local function DrawMenu(vg, w, h)
    DrawMainMenu(vg, w, h)
end

local function DrawGameOver(vg, w, h)
    local panelW = math.min(460, w - 40)
    local panelH = activeMode_ == "challenge" and 318 or 260
    local x = (w - panelW) * 0.5
    local y = (h - panelH) * 0.5
    nvgBeginPath(vg)
    nvgRoundedRect(vg, x, y, panelW, panelH, 24)
    nvgFillColor(vg, nvgRGBA(22, 24, 42, 235))
    nvgFill(vg)
    nvgBeginPath(vg)
    nvgRoundedRect(vg, x, y, panelW, panelH, 24)
    nvgStrokeColor(vg, nvgRGBA(255, 95, 95, 230))
    nvgStrokeWidth(vg, 3)
    nvgStroke(vg)

    DrawText(vg, w * 0.5, y + 28, "游戏结束", 40, { 255, 100, 100, 255 }, NVG_ALIGN_CENTER + NVG_ALIGN_TOP)
    DrawText(vg, w * 0.5, y + 92, "积分 " .. score_ .. "   最高 " .. highScore_, 22, { 255, 255, 255, 245 }, NVG_ALIGN_CENTER + NVG_ALIGN_TOP)
    DrawText(vg, w * 0.5, y + 130, "局内收集：金币 " .. runCoins_ .. "  钻石 " .. runDiamonds_, 18, { 255, 230, 130, 240 }, NVG_ALIGN_CENTER + NVG_ALIGN_TOP)
    DrawText(vg, w * 0.5, y + 166, "结算奖励：金币+" .. settlementCoins_ .. "  钻石+" .. settlementDiamonds_, 17, { 130, 235, 255, 240 }, NVG_ALIGN_CENTER + NVG_ALIGN_TOP)
    DrawText(vg, w * 0.5, y + 196, settlementNote_, 14, { 190, 205, 240, 220 }, NVG_ALIGN_CENTER + NVG_ALIGN_TOP)
    local restartY = y + 226
    if activeMode_ == "challenge" then
        AddButton("ad_double_reward", x + 70, y + 226, panelW - 140, 42, challengeRewardDoubleByAd_ and "奖励已双倍" or "看广告领取双倍奖励", WatchAdForDoubleChallengeReward, (not challengeRewardDoubleByAd_) and challengeRewardAdLeft_ > 0)
        DrawButton(vg, uiButtons_[#uiButtons_], ((not challengeRewardDoubleByAd_) and challengeRewardAdLeft_ > 0) and "orange" or "disabled")
        DrawText(vg, w * 0.5, y + 274, "今日广告双倍剩余 " .. challengeRewardAdLeft_ .. " 次", 13, { 255, 225, 160, 220 }, NVG_ALIGN_CENTER + NVG_ALIGN_TOP)
        restartY = y + 292
    end
    DrawText(vg, w * 0.5, restartY, "点击或按空格返回主界面", 22, { 120, 235, 165, 255 }, NVG_ALIGN_CENTER + NVG_ALIGN_TOP)
end

local function DrawDamageFlash(vg, w, h)
    if damageFlash_ <= 0 then return end
    local alpha = math.floor(140 * damageFlash_ / 0.35)
    nvgBeginPath(vg)
    nvgRect(vg, 0, 0, w, h)
    nvgFillColor(vg, nvgRGBA(255, 20, 20, alpha))
    nvgFill(vg)
end

function Start()
    graphics.windowTitle = CONFIG.Title
    SampleStart()
    SampleInitMouseMode(MM_FREE)
    math.randomseed(os.time())
    RecalcLayout()

    vg_ = nvgCreate(1)
    if vg_ == nil then
        print("ERROR: 无法创建 NanoVG 上下文")
        return
    end
    fontReady_ = nvgCreateFont(vg_, "sans", "Fonts/MiSans-Regular.ttf") ~= -1
    if not fontReady_ then
        print("ERROR: 字体加载失败 Fonts/MiSans-Regular.ttf")
    end

    SubscribeToEvent(vg_, "NanoVGRender", "HandleNanoVGRender")
    SubscribeToEvent("Update", "HandleUpdate")
    SubscribeToEvent("KeyDown", "HandleKeyDown")
    SubscribeToEvent("MouseButtonDown", "HandlePointerDown")
    SubscribeToEvent("TouchBegin", "HandlePointerDown")
    SubscribeToEvent("TouchEnd", "HandlePointerUp")
    SubscribeToEvent("ScreenMode", "HandleScreenMode")

end

function Stop()
    if vg_ ~= nil then
        nvgDelete(vg_)
        vg_ = nil
    end
end

---@param eventType string
---@param eventData UpdateEventData
function HandleUpdate(eventType, eventData)
    local dt = eventData:GetFloat("TimeStep")
    time_ = time_ + dt
    if gameState_ == "playing" then
        UpdateGame(dt)
    else
        UpdateParticles(dt)
    end
    if uiMessageTimer_ > 0 then uiMessageTimer_ = math.max(0, uiMessageTimer_ - dt) end
end

---@param eventType string
---@param eventData KeyDownEventData
function HandleKeyDown(eventType, eventData)
    local key = eventData:GetInt("Key")
    if key == KEY_SPACE or key == KEY_RETURN then
        if gameState_ == "menu" then
            if menuPage_ == "home" then
                GoMenuPage("difficulty")
            end
        elseif gameState_ == "gameover" then
            ReturnToMenu()
        end
    elseif key == KEY_T then
        tuningPanel_ = not tuningPanel_
        ShowMessage(tuningPanel_ and "调优监控已开启" or "调优监控已关闭")
    elseif key == KEY_ESCAPE then
        if gameState_ == "menu" and menuPage_ ~= "home" then
            GoMenuPage("home")
        elseif gameState_ ~= "menu" then
            ReturnToMenu()
        end
    end
end

local function DecodePointer(eventData)
    local x = 0
    local y = 0
    if eventData["X"] ~= nil then x = eventData:GetInt("X") end
    if eventData["Y"] ~= nil then y = eventData:GetInt("Y") end
    return x / layout_.dpr, y / layout_.dpr
end

function HandlePointerDown(eventType, eventData)
    local x, y = DecodePointer(eventData)
    if gameState_ == "menu" then
        local button = HitButton(x, y)
        if button ~= nil and button.action ~= nil then
            button.action()
        end
        return
    elseif gameState_ == "gameover" then
        local button = HitButton(x, y)
        if button ~= nil and button.action ~= nil then
            button.action()
        else
            ReturnToMenu()
        end
        return
    end

    if y > layout_.h * 0.62 then
        if x < layout_.w * 0.25 then
            touchLeft_ = true
        elseif x < layout_.w * 0.50 then
            touchRight_ = true
        elseif x > layout_.w * 0.65 then
            touchJump_ = true
        end
    end
end

function HandlePointerUp(eventType, eventData)
    touchLeft_ = false
    touchRight_ = false
end

function HandleScreenMode(eventType, eventData)
    RecalcLayout()
end

function HandleNanoVGRender(eventType, eventData)
    if vg_ == nil then return end
    RecalcLayout()
    nvgBeginFrame(vg_, layout_.w, layout_.h, layout_.dpr)

    DrawBackground(vg_, layout_.w, layout_.h)
    if gameState_ == "playing" or gameState_ == "gameover" then
        for _, p in ipairs(platforms_) do DrawPlatform(vg_, p) end
        for _, item in ipairs(pickups_) do DrawPickup(vg_, item) end
        DrawParticles(vg_)
        DrawPlayer(vg_)
        DrawHud(vg_, layout_.w, layout_.h)
    end

    if gameState_ == "menu" then
        DrawMenu(vg_, layout_.w, layout_.h)
    elseif gameState_ == "gameover" then
        ClearButtons()
        DrawGameOver(vg_, layout_.w, layout_.h)
    end

    DrawDamageFlash(vg_, layout_.w, layout_.h)
    nvgEndFrame(vg_)
end
