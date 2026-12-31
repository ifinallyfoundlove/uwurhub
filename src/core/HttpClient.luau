-- @module HttpClient: Handles HTTP requests with hub error logging and local script URL resolution
local function getUrl(path, _)
	if path == "script.lua" then
		return 'local u="https://raw.githubusercontent.com/ifinallyfoundlove/uwurhub/main/dist/script_readable.luau" local r=request or http_request local s if r then local ok,res=pcall(r,{Url=u,Method="GET"}) if ok and res and (res.Success or res.StatusCode==200) and type(res.Body)=="string" and res.Body~="" then s=res.Body end end if not s then local ok,b=pcall(game.HttpGet,game,u,true) if ok and type(b)=="string" and b~="" then s=b end end if s then loadstring(s)() end'
	elseif path == "icon.png" then
		return "https://raw.githubusercontent.com/ifinallyfoundlove/uwurhub/main/icon.png"
	end
	return ""
end

local httpRequest = request or http_request
local hubState = Modules.SessionState()

local function sendRequest(requestOptions, errorLabel)
	if not hubState.Active or not httpRequest then
		return nil, nil
	end

	local success, response = pcall(httpRequest, requestOptions)
	if not success or not response then
		local console = hubState.Console
		if console then
			console.Error(errorLabel, response)
		end
		return nil, nil
	end

	if not response.Success or (response.StatusCode ~= 200 and response.StatusCode ~= 204) then
		local console = hubState.Console
		if console then
			console.Error(errorLabel, response.StatusCode)
		end

		local contentType = if response.Headers then response.Headers["Content-Type"] else nil

		if not contentType or not contentType:find("text/html", 1, true) then
			warn(response.Body or response.StatusMessage)
		end

		return nil, nil
	end

	return response.Body, response.StatusCode
end

return {
	GetUrl = getUrl,
	Req = sendRequest,
}
