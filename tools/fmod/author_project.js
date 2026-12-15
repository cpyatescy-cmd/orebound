// Authors the Orebound FMOD Studio project.
//
// Run with fmodstudiocl:
//   fmodstudiocl -script tools/fmod/author_project.js audio/fmod/Orebound.fspro
//
// The script is idempotent: it clears generated content from the project, then
// recreates buses, banks, folders, events and instruments from the JSON tables
// below. Source WAVs are read from audio/fmod/source and imported into the
// project. Bank output is written to assets/audio/fmod/banks/Desktop.

(function () {
  var projectFile = studio.project.filePath.replace(/\\/g, "/");
  var projectRoot = projectFile.substring(0, projectFile.lastIndexOf("/"));
  var sourceDir = projectRoot + "/../source";
  var repoRoot = projectRoot + "/../../..";
  var bankOutput = repoRoot + "/assets/audio/fmod/banks";

  var BUS_DEFS = [
    { name: "Music", volume: -4 },
    { name: "SFX", volume: -2 },
    { name: "UI", volume: -3 },
    { name: "Ambient", volume: -6 }
  ];

  var BANK_DEFS = ["SFX", "Music", "UI", "Ambient"];

  var FOLDER_DEFS = ["Weapons", "Combat", "Ship", "UI", "World", "Music"];

  // folder, bank, bus, spatial, stereo, loop.
  var EVENT_DEFS = [
    { name: "Pulse", folder: "Weapons", file: "weapon_pulse", bank: "SFX", bus: "SFX", spatial: true, stereo: false, loop: false },
    { name: "Missile", folder: "Weapons", file: "weapon_missile", bank: "SFX", bus: "SFX", spatial: true, stereo: false, loop: false },
    { name: "Plasma", folder: "Weapons", file: "weapon_plasma", bank: "SFX", bus: "SFX", spatial: true, stereo: false, loop: false },
    { name: "Drone", folder: "Weapons", file: "weapon_drone", bank: "SFX", bus: "SFX", spatial: true, stereo: false, loop: false },

    { name: "Impact", folder: "Combat", file: "combat_impact", bank: "SFX", bus: "SFX", spatial: true, stereo: false, loop: false },
    { name: "Explosion", folder: "Combat", file: "combat_explosion", bank: "SFX", bus: "SFX", spatial: true, stereo: false, loop: false },
    { name: "Collapse", folder: "Combat", file: "combat_collapse", bank: "SFX", bus: "SFX", spatial: true, stereo: false, loop: false },

    { name: "Engine", folder: "Ship", file: "ship_engine", bank: "SFX", bus: "SFX", spatial: true, stereo: false, loop: true },
    { name: "Alarm", folder: "Ship", file: "ship_alarm", bank: "UI", bus: "UI", spatial: false, stereo: true, loop: false },
    { name: "Jump", folder: "Ship", file: "ship_jump", bank: "SFX", bus: "SFX", spatial: true, stereo: false, loop: false },
    { name: "WarpSpool", folder: "Ship", file: "ship_warp_spool", bank: "SFX", bus: "SFX", spatial: false, stereo: false, loop: false },

    { name: "Click", folder: "UI", file: "ui_click", bank: "UI", bus: "UI", spatial: false, stereo: true, loop: false },
    { name: "Confirm", folder: "UI", file: "ui_confirm", bank: "UI", bus: "UI", spatial: false, stereo: true, loop: false },
    { name: "Error", folder: "UI", file: "ui_error", bank: "UI", bus: "UI", spatial: false, stereo: true, loop: false },
    { name: "Scan", folder: "UI", file: "ui_scan", bank: "UI", bus: "UI", spatial: false, stereo: true, loop: false },
    { name: "Chime", folder: "UI", file: "ui_chime", bank: "UI", bus: "UI", spatial: false, stereo: true, loop: false },

    { name: "MiningLaser", folder: "World", file: "world_mining_laser", bank: "SFX", bus: "SFX", spatial: true, stereo: false, loop: true },
    { name: "StationAmbience", folder: "World", file: "world_station_ambience", bank: "Ambient", bus: "Ambient", spatial: true, stereo: true, loop: true },
    { name: "AnomalyHum", folder: "World", file: "world_anomaly_hum", bank: "Ambient", bus: "Ambient", spatial: true, stereo: false, loop: true },

    { name: "Explore", folder: "Music", file: "music_explore", bank: "Music", bus: "Music", spatial: false, stereo: true, loop: true },
    { name: "Combat", folder: "Music", file: "music_combat", bank: "Music", bus: "Music", spatial: false, stereo: true, loop: true }
  ];

  function clearGeneratedContent() {
    function clear(name) {
      var model = studio.project.model[name];
      if (model === undefined) { return; }
      var list = model.findInstances().slice();
      for (var i = 0; i < list.length; i++) {
        if (list[i].isMasterBank) { continue; }
        studio.project.deleteObject(list[i]);
      }
    }
    clear("Event");
    clear("EventFolder");
    clear("Bank");
    clear("MixerGroup");
    clear("AudioFile");
    clear("AudioTable");
    clear("DataFile");
    clear("Asset");
    clear("Snapshot");
    clear("Tag");
    clear("EffectPreset");
    clear("ParameterPreset");
    console.log("cleared generated FMOD content");
  }

  function createBuses() {
    var workspace = studio.project.workspace;
    var master = workspace.mixer.masterBus;
    var buses = {};
    for (var i = 0; i < BUS_DEFS.length; i++) {
      var def = BUS_DEFS[i];
      var bus = studio.project.create("MixerGroup");
      bus.name = def.name;
      bus.volume = def.volume;
      bus.output = master;
      master.relationships.input.add(bus);
      buses[def.name] = bus;
    }
    return buses;
  }

  function createBanks() {
    var workspace = studio.project.workspace;
    var banks = {};
    for (var i = 0; i < BANK_DEFS.length; i++) {
      var bank = studio.project.create("Bank");
      bank.name = BANK_DEFS[i];
      bank.folder = workspace.masterBankFolder;
      banks[BANK_DEFS[i]] = bank;
    }
    return banks;
  }

  function createFolders() {
    var workspace = studio.project.workspace;
    var folders = {};
    for (var i = 0; i < FOLDER_DEFS.length; i++) {
      var name = FOLDER_DEFS[i];
      var folder = studio.project.create("EventFolder");
      folder.name = name;
      folder.folder = workspace.masterEventFolder;
      folders[name] = folder;
    }
    return folders;
  }

  function createEvents(buses, banks, folders) {
    for (var i = 0; i < EVENT_DEFS.length; i++) {
      var def = EVENT_DEFS[i];
      var audioFile = studio.project.importAudioFile(sourceDir + "/" + def.file + ".wav");
      if (!audioFile) {
        console.log("ERROR: could not import " + def.file + ".wav");
        continue;
      }

      var event = studio.project.workspace.addEvent(def.name, def.spatial);
      event.folder = folders[def.folder];
      event.outputFormat = def.stereo ? 2 : 0;

      var track = event.addGroupTrack(def.name + " Track");
      track.mixerGroup.output = event.mixer.masterBus;
      event.mixer.masterBus.relationships.input.add(track.mixerGroup);
      event.mixerInput.output = buses[def.bus];

      var sound = track.addSound(event.timeline, "SingleSound", 0, audioFile.length);
      sound.audioFile = audioFile;
      sound.looping = def.loop;
      sound.name = def.name;
      if (def.loop) {
        var marker = event.markerTracks.length > 0 ? event.markerTracks[0] : event.addMarkerTrack();
        marker.addRegion(0, audioFile.length, "Loop", studio.project.regionLoopMode.Looping);
      }

      event.relationships.banks.add(banks[def.bank]);
      console.log("event " + event.getPath() + " -> bank:/" + def.bank + " length " + audioFile.length.toFixed(2));
    }
  }

  function main() {
    clearGeneratedContent();
    var buses = createBuses();
    var banks = createBanks();
    var folders = createFolders();
    studio.project.workspace.builtBanksOutputDirectory = bankOutput;
    createEvents(buses, banks, folders);
    studio.project.save();
    console.log("authored " + EVENT_DEFS.length + " events, banks output " + bankOutput);
  }

  main();
})();
