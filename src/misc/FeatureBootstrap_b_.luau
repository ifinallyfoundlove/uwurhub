-- @module FeatureBootstrap: Initializes feature modules, hooks, and server connection handlers
Modules.ItemCleanupLoop()
Modules.AutoRejoin()
Modules.MonsterTracker()
Modules.ParticleTracker()

local initModule1 = Modules.CloudTracker()
initModule1()

local initModule2 = Modules.PassiveAbilityTracker()
initModule2()
Modules.GummyBeeAlertHook()
Modules.MonsterEventHook()
Modules.DisableMovementHook()
Modules.LocalFxHook()
Modules.CollectibleHook()

local initModule3 = Modules.MarkTracker()
initModule3()

local initModule4 = Modules.DupedTokenTracker()
initModule4()

local connectionModule = Modules.WebSocketStub()
connectionModule.Connect()
return nil
