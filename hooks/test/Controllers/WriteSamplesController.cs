// 規範檢查的測試樣本：應標示寫入端點未指定 Policy、catch 內回傳例外訊息（不參與任何建置）
namespace backend.Controllers.WriteSamples;

[ApiController]
[Authorize]
public class WriteSamplesController : ControllerBase
{
    [HttpPost]
    public IActionResult Create(SampleRequest request)
    {
        try
        {
            return Ok();
        }
        catch (Exception ex)
        {
            return BadRequest(ApiResponse.Fail(ex.Message));
        }
    }

    // 以下不應標示：有 Policy、刻意只需登入、開放端點、BusinessException
    [HttpPut("{id:int}")]
    [Authorize(Policy = "sample.update")]
    public IActionResult Update(int id) => Ok();

    [HttpPost("logout")]
    [Authorize]
    public IActionResult Logout() => Ok();

    [HttpPost("login")]
    [AllowAnonymous]
    public IActionResult Login()
    {
        try
        {
            return Ok();
        }
        catch (BusinessException ex)
        {
            return BadRequest(ApiResponse.Fail(ex.Message));
        }
    }
}
