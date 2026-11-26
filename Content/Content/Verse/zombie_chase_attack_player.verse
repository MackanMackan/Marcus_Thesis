using { /Verse.org }
using { /Verse.org/Native }
using { /Fortnite.com/AI }
using { /Fortnite.com/Animation/PlayAnimation }
using { /Fortnite.com/Characters }
using { /Fortnite.com/Game }
using { /Fortnite.com/Playspaces }
using { /Verse.org/Assets }
using { /Verse.org/SceneGraph }
using { /Verse.org/Simulation }
using { /Verse.org/SpatialMath }
using {/invaliddomain/Marcus_Thesis/Content/Verse/tutorial}
using { /Fortnite.com/Devices }


zombie_chase_attack_player<public> := class(npc_behavior):

    @editable AttackRange:float = 150.0
    @editable AttackDamage:float = 10.0
    @editable AttackCooldown:float = 1.0
    @editable RetargetInterval:float = 2.0
    @editable AttackAnimation:?animation_sequence = false

    var GoldGiverDevice : gold_giver_device = gold_giver_device{}
    var ZombieMoveType : movement_type = movement_type.Walking
 
    OnBegin<override>()<suspends>:void =
        if:
            Agent := GetAgent[]
            Character := Agent.GetFortCharacter[]
            NPCEntity := GetEntity[]
            Actions := NPCEntity.GetComponent[npc_actions_component]
            SimEntity := Agent.GetSimulationEntity[]
        then:
            Tagged := SimEntity.FindCreativeObjectsWithTag(GoldGranterDeviceTag)

            for (Obj : Tagged, GoldDevice := gold_giver_device[Obj]):
                set GoldGiverDevice = GoldDevice
                
            Character.DamagedEvent().Subscribe(OnDamaged)
            Character.EliminatedEvent().Subscribe(OnEliminated)

            race:
                ChaseLoop(Character, Actions)
                Character.EliminatedEvent().Await()
        else:
            Print("zombie_chase_behavior: could not get character or npc_actions_component")

    # Runs every time the NPC takes damage.
    OnDamaged(Result:damage_result):void =
        Print("NPC took {Result.Amount} damage")
        if (Instigator := Result.Instigator?, Attacker := Instigator.GetInstigatorAgent[]):
            if (player[Attacker], Gold := Round[Result.Amount]):
                GoldGiverDevice.GivePlayerGold(Agent := Attacker, Amount:= Gold)
                Print("Damage came from a player")
 
    # Runs when the NPC is eliminated.
    OnEliminated(Result:elimination_result):void =
        if:
            Player := Result.EliminatingCharacter?
            Attacker := Player.GetAgent[]
            Character := Attacker.GetFortCharacter[]
            Gold := Round[Character.GetMaxHealth()*0.5]
        then:
            GoldGiverDevice.GivePlayerGold(Agent := Attacker, Amount:= Gold)
            Print("NPC was eliminated by another character")
        else:
            Print("NPC was eliminated by the environment")
 
    ChaseLoop(Zombie:fort_character, Actions:npc_actions_component)<suspends>:void =
        loop:
            if (not Zombie.IsActive[]):
                break
 
            if (Target := FindClosestPlayer[Zombie], TargetAgent := Target.GetAgent[]):
                NavTarget := MakeNavigationTarget(TargetAgent)
                Reached := race:
                    # Pathfind toward the moving player until within AttackRange.
                    block:
                        NavResult := Actions.NavigateTo(NavTarget, ?MovementType := ZombieMoveType, ?ReachRadius := AttackRange)
                        if (Error := NavResult.GetError[]):
                            if (Error = navigation_action_error_type.Unreachable or Error = navigation_action_error_type.Blocked):
                                Print("zombie_chase_behavior: target unreachable, check the navigation mesh")
                                Sleep(0.5)
                        logic{NavResult.GetSuccess[] = navigation_action_success_type.Reached}
                    # Periodically stop so a closer player can be picked.
                    block:
                        Sleep(RetargetInterval)
                        false
 
                if (Reached?):
                    Attack(Zombie, Target, Actions)
            else:
                # No player available yet.
                Sleep(1.0)
 
    Attack(Zombie:fort_character, Target:fort_character, Actions:npc_actions_component)<suspends>:void =
        if (IsInRange[Zombie, Target]):
            # Turn to face the player; finishes once facing them.
            if (TargetEntity := Target.GetEntity[]):
                Actions.Focus(TargetEntity, ?LockFocus := false)
            if (Anim := AttackAnimation?, Controller := Zombie.GetPlayAnimationController[]):
                # Try to match up the animation with the damage to player.
                Controller.Play(Anim, ?PlayRate := 2.0)
                Sleep(0.5)

            # Re-check range after the swing so players can dodge.
            if (IsInRange[Zombie, Target], Target.IsActive[]):
                Target.Damage(AttackDamage)
        Sleep(AttackCooldown)
 
    IsInRange(Zombie:fort_character, Target:fort_character)<transacts><decides>:void =
        ZombiePos := Zombie.GetGlobalTransform().Translation
        TargetPos := Target.GetGlobalTransform().Translation
        # Small margin because navigation stops right at the reach radius.
        DistanceForwardLeft(ZombiePos, TargetPos) <= AttackRange + 50.0
 
    # Returns the closest active player character, fails if there is none.
    FindClosestPlayer(Zombie:fort_character)<transacts><decides>:fort_character =
        NPCEntity := GetEntity[]
        Playspace := NPCEntity.GetPlayspaceForEntity[]
        From := Zombie.GetGlobalTransform().Translation
        var Best:?fort_character = false
        var BestDistance:float = Inf
        for (Player : Playspace.GetPlayers(), Character := Player.GetFortCharacter[], Character.IsActive[]):
            D := Distance(From, Character.GetGlobalTransform().Translation)
            if (D < BestDistance):
                set BestDistance = D
                set Best = option{Character}
        Best?

    UpdateZombieHealth<public>(HealthMultiplier:float):void=
        if (Character := GetAgent[].GetFortCharacter[]):
            NewHealth := Character.GetHealth() * HealthMultiplier
            Character.SetMaxHealth(NewHealth)
            Character.SetHealth(NewHealth)
            Print("New Zombie Health is {Character.GetHealth()}", ?Duration := 6.0)

    UpdateZombieMovetype<public>(MovementType:movement_type):void=
        set ZombieMoveType = MovementType