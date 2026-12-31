local obs = obslua
local request = os.getenv("XDG_RUNTIME_DIR") .. "/obs-save-replay"
local function check_request()
  if os.remove(request) and obs.obs_frontend_replay_buffer_active() then
    obs.obs_frontend_replay_buffer_save()
  end
end
function script_load(settings)
  os.remove(request)
  obs.timer_add(check_request, 200)
end
function script_unload()
  obs.timer_remove(check_request)
end
