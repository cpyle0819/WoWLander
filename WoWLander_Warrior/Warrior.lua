-- Each ability lists the keys it prefers, best first. Abilities are placed in
-- order, so an upgrade like Mortal Strike takes the best key once learned and
-- Heroic Strike moves to its second choice.
--
-- An entry with a talent is only placed once that talent is learned.
--
-- The same key does the same job in every stance:
--   E main attack    Q get to or get hold of a target    R interrupt
--   F reactive hit   C debuff     V slow or disarm       X area attack
--   4 the stance's long cooldown
-- A key that opens a panel (C by default) is left alone. Its job moves to T,
-- and whatever wanted T takes the next free shared key.
WoWLander.RegisterClass("WARRIOR",{
    title="Warrior",
    warning="A and D will strafe, and the mouse wheel will change stance (hold Shift to zoom).",
    stances={
        {name="Battle Stance",page=7,abilities={
            {"Mortal Strike","E"},{"Bloodthirst","E"},{"Shield Slam","E"},
            {"Charge","Q"},
            {"Overpower","F"},
            {"Shield Bash","R"},
            {"Execute","2"},
            {"Victory Rush","3"},
            {"Heroic Strike","E","1"},
            {"Rend","C"},
            {"Hamstring","V"},
            {"Thunder Clap","X"},
            {"Spearing Strike","G"},
            {"Mocking Blow","G"},
            {"Retaliation","4"},
            {"Sunder Armor","G","4"}
        }},
        {name="Defensive Stance",page=8,abilities={
            {"Shield Slam","E"},{"Mortal Strike","E"},{"Bloodthirst","E"},
            {"Shield Block","E","2"},
            {"Taunt","Q"},
            {"Revenge","F"},
            {"Shield Bash","R"},
            {"Sunder Armor","C"},
            {"Victory Rush","3"},
            {"Heroic Strike","1"},
            {"Disarm","V"},
            {"Thunder Clap","X"},
            {"Shield Wall","4"},
            {"Charge","G",talent="Vanguard"},
            {"Rend","G","2"}
        }},
        {name="Berserker Stance",page=9,abilities={
            {"Bloodthirst","E"},{"Mortal Strike","E"},{"Shield Slam","E"},
            {"Intercept","Q"},
            {"Whirlwind","F"},
            {"Pummel","R"},
            {"Execute","2"},
            {"Victory Rush","3"},
            {"Heroic Strike","E","1"},
            {"Sunder Armor","C"},
            {"Hamstring","V"},
            {"Berserker Rage","X"},
            {"Recklessness","4"}
        }}
    },
    shared={
        {"Battle Shout","T"},
        {"Cleave","Z"},
        {"Bloodrage","THUMB","S-E"},
        {"Slam","S-F"},
        {"Challenging Shout","S-Q"},
        {"Concussion Blow","S-R"},
        {"Piercing Howl","S-C"},
        {"Sweeping Strikes","S-2"},
        {"Death Wish","S-3"},
        {"Demoralizing Shout","S-X"},
        {"Intimidating Shout","S-V"},
        {"Reckless Swings","S-1"},
        {"Last Stand","S-4"},
        {"War Stomp","S-G"},{"Blood Fury","S-G"},{"Berserking","S-G"},{"Will of the Forsaken","S-G"},
        {"Stoneform","S-G"},{"Escape Artist","S-G"},{"Shadowmeld","S-G"},{"Perception","S-G"}
    },
    ignore={"Attack","Auto Attack"},
    wheel={
        Up={{2,"Battle Stance"},{1,"Berserker Stance"}},
        Down={{3,"Battle Stance"},{1,"Defensive Stance"}}
    },
    ids={
        ["Battle Stance"]=2457,["Defensive Stance"]=71,["Berserker Stance"]=2458,
        Charge=100,Overpower=7384,["Shield Bash"]=72,Execute=5308,["Heroic Strike"]=78,Rend=772,
        Hamstring=1715,["Thunder Clap"]=6343,["Mocking Blow"]=694,Retaliation=20230,
        ["Shield Block"]=2565,Taunt=355,Revenge=6572,["Sunder Armor"]=7386,Disarm=676,["Shield Wall"]=871,
        Intercept=20252,Whirlwind=1680,Pummel=6552,["Berserker Rage"]=18499,Recklessness=1719,
        ["Mortal Strike"]=12294,Bloodthirst=23881,["Shield Slam"]=23922,["Victory Rush"]=34428,
        ["Battle Shout"]=6673,Cleave=845,Bloodrage=2687,Slam=1464,["Challenging Shout"]=1161,
        ["Concussion Blow"]=12809,["Piercing Howl"]=12323,["Demoralizing Shout"]=1160,
        ["Intimidating Shout"]=5246,["Last Stand"]=12975,["War Stomp"]=20549,["Blood Fury"]=20572,
        ["Will of the Forsaken"]=7744,Stoneform=20594,["Escape Artist"]=20589,Perception=20600,
        ["Spearing Strike"]=1310222,Vanguard=1310317,
        Attack=6603
    }
})
