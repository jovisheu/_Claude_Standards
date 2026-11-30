using backend.DTOs.Auth;

namespace backend.Services.Auth;

public interface IAuthService
{
    AuthOptionsResult GetOptions();

    Task<LoginResult> LoginAsync(LoginRequest request);

    Task ChangeExpiredPasswordAsync(ChangeExpiredPasswordRequest request);

    /// <summary>申請忘記密碼；不論帳號與 Email 是否相符都不丟出例外（回相同訊息）</summary>
    Task ForgotPasswordAsync(ForgotPasswordRequest request);

    Task ResetPasswordAsync(ResetPasswordRequest request);

    Task<CurrentBasicUserResult> GetCurrentBasicUserAsync(int basicUserId);

    /// <summary>登出：撤銷目前的 JWT（記錄 jti 至到期為止），並清除已到期的登出紀錄</summary>
    Task LogoutAsync(string username, string jti, DateTime expiresAt);
}
