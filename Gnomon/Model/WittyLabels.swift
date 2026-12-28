//
//  WittyLabels.swift
//  Gnomon
//
//  Per-category localized captions (PRD §5.5.1).
//  Gamer humor + fantasy-novel wit.
//  Shuffled only when category *changes* to avoid flicker.
//

import Foundation

public enum WittyLabels {
    public static let phrases: [LuxCategory: [String]] = [
        .pitchDark: [
            String(localized: "Darkness so deep, even the Rogue lost stealth."),
            String(localized: "The bird that drinks tears would feel right at home."),
            String(localized: "Cave-coding detected. Vitamin D critically low."),
            String(localized: "Shadow Resonance triggered. Sleep to dispel."),
            String(localized: "A blade drawn in this dark would cut nothing but doubt."),
            String(localized: "The Lich King called. He wants his ambiance back."),
            String(localized: "Not all who wander in darkness are lost — some just forgot the light switch."),
            String(localized: "Those who fear the dark have never bled in daylight."),
            String(localized: "Priest's Power Word: Fortitude fading. Light needed."),
            String(localized: "Even shadows need something to cling to. Turn on a lamp."),
        ],
        .veryDim: [
            String(localized: "Candlelight vibes. A glass of wine wouldn't hurt."),
            String(localized: "The Goldshire Inn glows softer than this. Cozy."),
            String(localized: "Firelight flickers. Good light for telling old stories."),
            String(localized: "+1 Charisma buff active. Date-night lighting."),
            String(localized: "A tear shed in dim light still finds its way down."),
            String(localized: "Night-raid-ready illumination. Grab your gear."),
            String(localized: "The innkeeper is working late. A quiet evening."),
            String(localized: "Every wound looks kinder by candlelight."),
            String(localized: "Arcane glow is unstable. Mana reserves low."),
            String(localized: "The bird that drinks blood hunts best at dusk."),
        ],
        .dimIndoor: [
            String(localized: "Cozy workshop lighting. Creative mode: ON."),
            String(localized: "Perfect light for reading — or plotting a raid."),
            String(localized: "Guild hall ambiance. Time to plan the next boss pull."),
            String(localized: "The library hums with quiet magic. Researching?"),
            String(localized: "One who reads by dim light learns to see what others miss."),
            String(localized: "NPC spawn imminent. Stay alert."),
            String(localized: "Soul-bind comfort level. Nice."),
            String(localized: "Elite-mob-hunting brightness. Bring potions."),
            String(localized: "A prayer room's gentle glow. Peaceful."),
            String(localized: "Council chamber lighting. Big decisions ahead."),
        ],
        .office: [
            String(localized: "Standard office lighting. Daily quests await."),
            String(localized: "A faint scent of overtime lingers in the air."),
            String(localized: "Typical human activity zone detected."),
            String(localized: "Quest-ready brightness. Time to farm some gold!"),
            String(localized: "Stormwind Square energy. Just another day of adventure."),
            String(localized: "Eat, work, repeat — even heroes must hit max level."),
            String(localized: "+5 Worker Stamina buff applied."),
            String(localized: "The sword that cuts best is the one swung without hesitation."),
            String(localized: "Even the farmers of Azeroth toil under this light."),
            String(localized: "Orgrimmar war-room glow. Battle stations!"),
        ],
        .bright: [
            String(localized: "Bright and lively! Something good happening today?"),
            String(localized: "Vitamin D synthesis: initiating."),
            String(localized: "Elwynn Forest on a sunny afternoon. Adventure calls!"),
            String(localized: "Mage's Arcane Intellect buff feels like this."),
            String(localized: "+10 Energy recharged. PVP-ready!"),
            String(localized: "Those who have bled enough learn to love the light."),
            String(localized: "The plains are sun-drenched. The Tauren rejoice."),
            String(localized: "A hero's journey begins at this brightness level."),
            String(localized: "Battle Shout active. Party attack power +5%!"),
            String(localized: "Light this generous asks nothing in return — enjoy it."),
        ],
        .softDaylight: [
            String(localized: "Warm sunlight streaming in. Lovely."),
            String(localized: "Photosynthesis commencing. Be the plant you were meant to be."),
            String(localized: "You might want to close the curtains a bit."),
            String(localized: "Summer Festival in progress. Type /dance!"),
            String(localized: "Legendary-grade sunshine. Use immediately!"),
            String(localized: "Golden plains shimmer. Epic ring drop incoming!"),
            String(localized: "Light of the Naaru pouring in. (Not a Priest, though.)"),
            String(localized: "The bird that drinks tears flew toward the sun and never looked back."),
            String(localized: "Harvest Festival glow. The fields are golden."),
            String(localized: "Every scar shines silver in light this warm."),
        ],
        .directSunlight: [
            String(localized: "Grab your sunglasses. Seriously."),
            String(localized: "Your monitor is struggling... send help."),
            String(localized: "Ragnaros-level radiance. Run for cover!"),
            String(localized: "Nuclear-grade brightness. Close the window. Now."),
            String(localized: "Solar damage +100%. Take cover immediately!"),
            String(localized: "Tanaris desert vibes. Dehydration debuff soon."),
            String(localized: "A blade reflects the sun — the wise sheathe it, the fool stares."),
            String(localized: "Your eyes are precious. Summoning a Frost Mage..."),
            String(localized: "The sun does not forgive, but it does not lie either."),
            String(localized: "Even the bird that drinks blood would seek shade here."),
        ],
    ]

    /// Picks a phrase for the given category. Seed drives which of the 10
    /// phrases is shown; callers reseed on every sync so users see variety
    /// as the app runs.
    public static func pick(for category: LuxCategory, seed: Int = 0) -> String {
        let pool = phrases[category] ?? ["..."]
        guard !pool.isEmpty else { return "..." }
        let index = ((seed % pool.count) + pool.count) % pool.count
        return pool[index]
    }
}
