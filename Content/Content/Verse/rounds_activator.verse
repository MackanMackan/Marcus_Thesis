
using { /Fortnite.com/Devices }
using { /Verse.org/Simulation }
using { /UnrealEngine.com/Temporary/Diagnostics }
using {/UnrealEngine.com/Temporary/UI}
using { /Fortnite.com/Game }
using { /Fortnite.com/Playspaces }
using { /Verse.org/SceneGraph }
using { /Fortnite.com/Devices }
using { /Fortnite.com/AI }

rounds_activator := class(creative_device):

    @editable SpawnSettings : []rounds_spawn_settings = array{}
    @editable TimeBetweenRounds : float = 30.0
    
    var ActiveRound : int = 0
    
    var NpcSpawners:[]npc_spawner_device = array{}
    var ZombiesAlive:int = 0

    OnBegin<override>()<suspends>:void=
        if:
            SimEntity := GetSimulationEntity[]
        then:
            set NpcSpawners = for:
                NpcSpawnerTagged : SimEntity.FindCreativeObjectsWithTag(NpcSpawnerTag)
                Spawner := npc_spawner_device[NpcSpawnerTagged]
            do:
                Spawner
            
        Print("Found {NpcSpawners.Length} NPC spawners")

        for (Spawner : NpcSpawners):
            Spawner.SpawnedEvent.Subscribe(OnZombieSpawned)
            Spawner.EliminatedEvent.Subscribe(OnZombieEliminated)
            Spawner.Enable()

        spawn {StartNewRound()}
    
    OnZombieSpawned(Agent:agent):void =
        set ZombiesAlive += 1
        Print("Zombies alive: {ZombiesAlive}")
        if (NPCZombie := zombie_chase_attack_player[Agent.GetNPCBehavior[]], RoundSettings := SpawnSettings[ActiveRound-1]):
            NPCZombie.UpdateZombieHealth(RoundSettings.HealthMultiplier)
            NPCZombie.UpdateZombieMovetype(RoundSettings.MoveType)
            Print("Set zombie new health of {RoundSettings.HealthMultiplier}")
    
    OnZombieEliminated(Result:device_ai_interaction_result):void =
        set ZombiesAlive -= 1
        Print("Zombie eliminated, {ZombiesAlive} left")

        if(ZombiesAlive = 0):
            Print("End Off Round")
            spawn {StartNewRound()}

    SpawnZombies():void=
        if (NpcSpawners.Length = 0):
            Print("No spawners found, check the tag on your NPC Spawners")
            return

        if (RoundSettings := SpawnSettings[ActiveRound-1], Count := RoundSettings.Amount):
            for (I := 0..Count - 1):
                if (Spawner := NpcSpawners[Mod[I, NpcSpawners.Length]]):
                    Spawner.Spawn()
                    Print("Spawning zombie {I + 1} of {Count}")    
        else:
            Print("Spawn settings not found, fallback spawning")
            for (I := 0..ActiveRound - 1):
                if (Spawner := NpcSpawners[Mod[I, NpcSpawners.Length]]):
                    Spawner.Spawn()
                    Print("Spawning zombie {I + 1} of {ActiveRound}")

            
            

    StartNewRound()<suspends>:void=
        Sleep(TimeBetweenRounds)
        set ActiveRound += 1
        Print("Starting round {ActiveRound}")
        SpawnZombies()
        
rounds_spawn_settings := struct<concrete>:
    @editable Amount:int = 0
    @editable HealthMultiplier:float = 1.0
    @editable MoveType:movement_type = movement_type.Walking